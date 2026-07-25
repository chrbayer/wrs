extends SceneTree

## Post-submit order test (#57) — TWO human clients on one real server.
##
## Once a player has submitted their turn the server must refuse any further order, and it must SAY
## SO. It used to drop such orders in silence (`_queue_order` returned early), which is what made
## the reported bug so confusing: the client had already applied the order to its own board
## optimistically, so the player watched a fleet fly that no other player — not even an ally — could
## see, until the next state snapshot quietly undid it.
##
## Two humans are what makes this deterministic: with A submitted and B still deciding, the round
## cannot resolve, so A stays in the submitted state for as long as the test needs.
##
##   1. A submits its turn (B does not).
##   2. A sends a send_fleet order anyway  ->  server must answer `order_rejected`.
##   3. B submits, the round resolves      ->  that fleet must NOT exist in the resolved state.
##
## Step 3 is the one that matters: a rejection message would be cosmetic if the order still landed.
##
## Run via `./run_mp_test.sh postsubmit`, or directly:
##     godot --headless --script res://tools/post_submit_test.gd

const PROBE_FIGHTERS := 7    # distinctive size, so the fleet is identifiable in the state

var _a: WebSocketPeer
var _b: WebSocketPeer
var _a_id := -1
var _b_id := -1
var _code := ""
var _phase := "connect"
var _b_join_sent := false
var _home_id := -1
var _target_id := -1
var _rejected := false
var _reject_reason := ""
var _resolved := false
var _probe_found := false
var _done := false
var _log: Array[String] = []
var _t0 := Time.get_ticks_msec()


func _init() -> void:
	_a = WebSocketPeer.new()
	_b = WebSocketPeer.new()
	if _a.connect_to_url("ws://127.0.0.1:7778") != OK:
		print("[psub] client A could not connect"); quit(1)


func _process(_d: float) -> bool:
	_a.poll()
	_b.poll()
	if _phase == "connect" and _a.get_ready_state() == WebSocketPeer.STATE_OPEN:
		_phase = "creating"
		_send(_a, {"type": "create_game", "protocol": ShipTypes.PROTOCOL_VERSION,
			"player_name": "PostSubmitA",
			"settings": {"max_players": 3,
				"slots": [{"type": "human"}, {"type": "human"},
					{"type": "ai", "tactic": Player.AiTactic.BALANCED}],
				"galaxy_size": "small", "victory": "dom60", "public": false, "diplomacy": true}})
	if not _b_join_sent and not _code.is_empty() and _b.get_ready_state() == WebSocketPeer.STATE_OPEN:
		_b_join_sent = true
		_send(_b, {"type": "join_game", "protocol": ShipTypes.PROTOCOL_VERSION,
			"game_code": _code, "player_name": "PostSubmitB", "password": ""})
	_drain(_a, true)
	_drain(_b, false)
	if not _done and Time.get_ticks_msec() - _t0 > 120000:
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
	match str(msg.get("type", "")):
		"error":
			print("[psub] %s server error: %s" % ["A" if is_a else "B", msg.get("message", "")])
		"game_joined":
			if is_a:
				_a_id = int(msg.get("player_id", -1))
				_code = str(msg.get("game_code", ""))
				if _b.connect_to_url("ws://127.0.0.1:7778") != OK:
					_report(false, "client B could not connect")
			else:
				_b_id = int(msg.get("player_id", -1))
				_send(_a, {"type": "start_game"})
		"game_started":
			if is_a:
				_begin(msg.get("state", {}))
		"order_rejected":
			if is_a:
				_rejected = true
				_reject_reason = str(msg.get("reason", ""))
				_log.append("A's post-submit order was rejected: '%s'" % _reject_reason)
				# Only now let B submit, so the round resolves with A's order definitively out.
				_send(_b, {"type": "end_turn"})
		"turn_resolved":
			if is_a and not _resolved:
				_resolved = true
				_check_state(msg.get("state", {}))
				_finish()


## A picks a home system and a target, submits its turn, then tries to send a fleet anyway.
func _begin(state: Dictionary) -> void:
	_phase = "probing"
	for s in state.get("systems", []):
		if int(s.get("owner_id", -2)) == _a_id:
			_home_id = int(s.get("system_id", -1))
			break
	for s in state.get("systems", []):
		var sid := int(s.get("system_id", -1))
		if sid != _home_id and int(s.get("owner_id", -2)) != _a_id:
			_target_id = sid
			break
	if _home_id < 0 or _target_id < 0:
		_report(false, "no usable home/target system in the initial state")
		return
	_send(_a, {"type": "end_turn"})
	_log.append("A submitted its turn (B has not)")
	_send(_a, {"type": "send_fleet", "source": _home_id, "target": _target_id,
		"fighters": PROBE_FIGHTERS, "bombers": 0})
	_log.append("A then tried to send %d fighters S%d→S%d anyway" % [
		PROBE_FIGHTERS, _home_id, _target_id])
	# Safety net: if the server stays silent (the bug), B still has to submit or nothing resolves
	# and the failure would read as a timeout instead of "the order was swallowed".
	await create_timer(6.0).timeout
	if not _rejected:
		_log.append("no order_rejected arrived within 6s — releasing B so the round still resolves")
		_send(_b, {"type": "end_turn"})


## The decisive check: A's refused fleet must not exist in the resolved state.
func _check_state(state: Dictionary) -> void:
	for f in state.get("fleets", []):
		if int((f as Dictionary).get("owner_id", -1)) != _a_id:
			continue
		if int((f as Dictionary).get("fighter_count", 0)) != PROBE_FIGHTERS:
			continue
		if int((f as Dictionary).get("source_system_id", -1)) != _home_id:
			continue
		_probe_found = true
		_log.append("the refused fleet IS in the resolved state — the order landed after all")


func _finish() -> void:
	var ok: bool = _rejected and not _probe_found
	var detail := "server refused with '%s', fleet absent from the resolved state" % _reject_reason
	if not _rejected:
		detail = "the post-submit order was swallowed WITHOUT an order_rejected reply"
		if _probe_found:
			detail += " AND it took effect"
	elif _probe_found:
		detail = "rejection was sent but the fleet still exists — the rejection is cosmetic"
	_report(ok, detail)


func _report(ok: bool, detail: String) -> void:
	if _done:
		return
	for l in _log:
		print("[psub]   ", l)
	print("[psub] RESULT %s — orders after submit are refused AND ineffective — %s" % [
		"PASS" if ok else "FAIL", detail])
	_done = true
	quit(0 if ok else 1)
