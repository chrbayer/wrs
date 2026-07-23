extends SceneTree

## MP multi-client test (ToDo #5) — TWO human clients plus an AI slot on one real server, played over
## several rounds. Run via `./run_mp_test.sh multiclient`, or directly:
##     godot --headless --script res://tools/mp_multiclient_test.gd
##
## Both clients live in this one process as two WebSocketPeers — a second OS process would add
## orchestration without adding coverage, since the server sees two independent peers either way.
##
## Covers what a single-client run cannot:
##   * a private chat message actually reaches the OTHER human (CH-21 routing, not just an echo)
##   * an alliance negotiated over the wire is visible to BOTH parties and forms once both approve
##     (AL-27/AL-28 personalised events and state)
##   * several rounds resolve with two humans plus an AI in the same session (FUT-46 ordering under
##     more than one human submitter)
##
## The AI slot is heuristic by default so the test stays fast and needs no inference server.
## Set WRS_MP_TEST_LLM=1 to make it an LLM slot instead (needs a reachable endpoint on the SERVER;
## without one every LLM turn falls back to the heuristic, LM-35, and the test still passes).

const ROUNDS := 4
const CHAT_TEXT := "multiclient probe: do you read me"

var _a: WebSocketPeer
var _b: WebSocketPeer
var _a_id := -1
var _b_id := -1
var _code := ""
var _phase := "connect"
var _rounds_a := 0
var _rounds_b := 0
var _ended_this_round := {}
var _chat_seen_by_b := false
var _neg_id := ""
var _neg_seen := {}          # player_id -> true, negotiation visible in that client's state
var _alliance_seen := {}     # player_id -> true, formed alliance visible in that client's state
var _approved := {}
var _log: Array[String] = []
var _t0 := Time.get_ticks_msec()
var _done := false
var _b_join_sent := false

func _init() -> void:
	_a = WebSocketPeer.new()
	_b = WebSocketPeer.new()
	if _a.connect_to_url("ws://127.0.0.1:7778") != OK:
		print("[multi] client A could not connect"); quit(1)

func _process(_d: float) -> bool:
	_a.poll()
	_b.poll()
	if _phase == "connect" and _a.get_ready_state() == WebSocketPeer.STATE_OPEN:
		_phase = "creating"
		var llm: bool = OS.get_environment("WRS_MP_TEST_LLM") == "1"
		var ai_slot := {"type": "ai", "tactic": Player.AiTactic.LLM, "persona": "warden"} if llm \
			else {"type": "ai", "tactic": Player.AiTactic.BALANCED}
		_send(_a, {"type": "create_game", "protocol": ShipTypes.PROTOCOL_VERSION,
			"player_name": "ClientA",
			"settings": {"max_players": 3,
				"slots": [{"type": "human"}, {"type": "human"}, ai_slot],
				"galaxy_size": "small", "victory": "dom60", "public": false, "diplomacy": true}})
		print("[multi] A creates a 3-slot game (2 humans + %s AI)" % ("LLM" if llm else "heuristic"))
	# Once B's socket is open and we have A's game code, B joins. Driven here, not off A's lobby_state
	# (that arrives before B has connected, so it can never see B open).
	if not _b_join_sent and not _code.is_empty() and _b.get_ready_state() == WebSocketPeer.STATE_OPEN:
		_b_join_sent = true
		_phase = "joining"
		_send(_b, {"type": "join_game", "protocol": ShipTypes.PROTOCOL_VERSION,
			"game_code": _code, "player_name": "ClientB", "password": ""})
		print("[multi] B joins game %s" % _code)
	_drain(_a, true)
	_drain(_b, false)
	if not _done and Time.get_ticks_msec() - _t0 > 180000:
		_report(false, "timed out in phase " + _phase)
	return _done

func _send(peer: WebSocketPeer, d: Dictionary) -> void:
	peer.send_text(JSON.stringify(d))

func _drain(peer: WebSocketPeer, is_a: bool) -> void:
	if peer.get_ready_state() != WebSocketPeer.STATE_OPEN:
		return
	while peer.get_available_packet_count() > 0:
		var msg = JSON.parse_string(peer.get_packet().get_string_from_utf8())
		if typeof(msg) == TYPE_DICTIONARY:
			_handle(msg, is_a)

func _handle(msg: Dictionary, is_a: bool) -> void:
	var who := "A" if is_a else "B"
	match str(msg.get("type", "")):
		"error":
			print("[multi] %s server error: %s" % [who, msg.get("message", "")])
		"game_joined":
			if is_a:
				_a_id = int(msg.get("player_id", -1))
				_code = str(msg.get("game_code", ""))
				print("[multi] A joined as p%d, code %s — B connecting" % [_a_id, _code])
				if _b.connect_to_url("ws://127.0.0.1:7778") != OK:
					_report(false, "client B could not connect")
			else:
				_b_id = int(msg.get("player_id", -1))
				print("[multi] B joined as p%d — A starts the game" % _b_id)
				_send(_a, {"type": "start_game"})
		"game_started":
			if is_a:
				_phase = "playing"
				# One chat and one alliance offer, both aimed at the other HUMAN.
				_send(_a, {"type": "chat_send", "text": CHAT_TEXT, "recipient_id": _b_id,
					"anonymous": false})
				# Canonical shape: target_id at top level, notice_rounds INSIDE terms (see network_client).
				_send(_a, {"type": "alliance_negotiate", "target_id": _b_id,
					"terms": {"notice_rounds": 1}})
				print("[multi] A sent a 1:1 chat and an alliance offer to B")
			_scan_state(msg.get("state", {}), is_a)
			_end_turn(is_a)
		"chat_message":
			if not is_a and str(msg.get("text", "")) == CHAT_TEXT \
					and int(msg.get("sender_id", -1)) == _a_id:
				_chat_seen_by_b = true
				_log.append("B received A's 1:1 message")
		"alliance_event":
			_log.append("%s got alliance_event '%s'" % [who, msg.get("event", "?")])
		"turn_resolved":
			if is_a: _rounds_a += 1
			else: _rounds_b += 1
			_scan_state(msg.get("state", {}), is_a)
			if mini(_rounds_a, _rounds_b) >= ROUNDS:
				if _rounds_a == _rounds_b:
					_finish()
			else:
				_end_turn(is_a)

## Both humans must submit before the server resolves, so each client ends its own turn once per round.
func _end_turn(is_a: bool) -> void:
	var key := "%s_%d" % ["A" if is_a else "B", _rounds_a if is_a else _rounds_b]
	if _ended_this_round.has(key):
		return
	_ended_this_round[key] = true
	_send(_a if is_a else _b, {"type": "end_turn"})

## Read the personalised negotiation/alliance lists (AL-28) out of whichever state message arrived.
func _scan_state(state: Dictionary, is_a: bool) -> void:
	var pid := _a_id if is_a else _b_id
	for neg in state.get("negotiations", []):
		var nid := str(neg.get("negotiation_id", ""))
		if nid.is_empty():
			continue
		if not _neg_seen.has(pid):
			_neg_seen[pid] = true
			_log.append("%s sees negotiation %s" % ["A" if is_a else "B", nid])
		_neg_id = nid
		# Both parties approve; with empty terms there is no payment logistics to settle first.
		if not _approved.has(pid):
			_approved[pid] = true
			_send(_a if is_a else _b, {"type": "alliance_approve", "negotiation_id": nid})
	for al in state.get("alliances", []):
		if str(al.get("status", "")) == "active" and not _alliance_seen.has(pid):
			_alliance_seen[pid] = true
			_log.append("%s sees the ACTIVE alliance with p%s" % [
				"A" if is_a else "B", al.get("partner_id", "?")])

func _finish() -> void:
	var rounds_ok: bool = _rounds_a >= ROUNDS and _rounds_b >= ROUNDS
	var neg_ok: bool = _neg_seen.size() >= 2          # both parties saw the offer
	var alliance_ok: bool = _alliance_seen.size() >= 2 # and it formed for both
	_report(rounds_ok and _chat_seen_by_b and neg_ok and alliance_ok,
		"rounds A/B %d/%d, chat delivered to the other human: %s, both saw the offer: %s, alliance active for both: %s"
		% [_rounds_a, _rounds_b, _chat_seen_by_b, neg_ok, alliance_ok])

func _report(ok: bool, detail: String) -> void:
	if _done:
		return
	for l in _log:
		print("[multi]   ", l)
	print("[multi] RESULT %s — multiclient — %s" % ["PASS" if ok else "FAIL", detail])
	_done = true
	quit(0 if ok else 1)
