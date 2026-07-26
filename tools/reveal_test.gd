extends SceneTree

## Fog stays on while the game runs (FUT-48 stage 3, SC-08 — positive control over the wire).
##
## Stage 3 carves an exception into `serialize_for_player()`, the function whose entire job is to
## filter: the fog lifts for a player who is out, and for everyone once the game ends. The dangerous
## direction of such an exception is that it is too WIDE, so this guards exactly that against a real
## server: while two humans are playing, neither may receive a revealed state, and A must not
## receive B's systems.
##
## Deliberately NOT tested here: that the reveal itself arrives. Both of its doors need a game state
## this harness cannot reach cheaply — an elimination needs one player to actually conquer another,
## and a game over needs a winner. `stats_snapshot_test.gd` drives both directly instead (it can set
## `is_eliminated` / `game_ended` on a hand-built board) and additionally checks WHAT the reveal
## contains: the map, but not other players' standing orders, fog memory or AI tactics. What no
## automated test covers is the endgame broadcast in `_on_game_over` — noted rather than papered over.
##
## Run via `./run_mp_test.sh reveal`, or directly:
##     godot --headless --script res://tools/reveal_test.gd

const ROUNDS_BEFORE_CHECK := 2

var _a: WebSocketPeer
var _b: WebSocketPeer
var _a_id := -1
var _b_id := -1
var _code := ""
var _b_join_sent := false
var _created := false
var _rounds := 0
var _checked := false
var _leak := false
var _saw_enemy_system := false
var _systems_seen := 0
var _done := false
var _log: Array[String] = []
var _t0 := Time.get_ticks_msec()


func _init() -> void:
	_a = WebSocketPeer.new()
	_b = WebSocketPeer.new()
	if _a.connect_to_url("ws://127.0.0.1:7778") != OK:
		print("[rev] client A could not connect"); quit(1)


func _process(_d: float) -> bool:
	_a.poll()
	_b.poll()
	if not _created and _a.get_ready_state() == WebSocketPeer.STATE_OPEN:
		_created = true
		_send(_a, {"type": "create_game", "protocol": ShipTypes.PROTOCOL_VERSION,
			"player_name": "RevealA",
			"settings": {"max_players": 2,
				"slots": [{"type": "human"}, {"type": "human"}],
				"galaxy_size": "small", "victory": "dom60", "public": false,
				"fow": true, "seed": 515151}})
	if not _b_join_sent and not _code.is_empty() and _b.get_ready_state() == WebSocketPeer.STATE_OPEN:
		_b_join_sent = true
		_send(_b, {"type": "join_game", "protocol": ShipTypes.PROTOCOL_VERSION,
			"game_code": _code, "player_name": "RevealB", "password": ""})
	_drain(_a, true)
	_drain(_b, false)
	if not _done and Time.get_ticks_msec() - _t0 > 90000:
		_report(false, "timed out after %d rounds" % _rounds)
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
			print("[rev] %s server error: %s" % ["A" if is_a else "B", msg.get("message", "")])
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
			_scan(msg.get("state", {}), is_a)
			_send(_a if is_a else _b, {"type": "end_turn"})
		"game_state_update":
			_scan(msg.get("state", {}), is_a)
		"turn_resolved":
			if is_a:
				_rounds += 1
			_scan(msg.get("state", {}), is_a)
			if not _checked:
				_send(_a if is_a else _b, {"type": "end_turn"})


func _scan(state: Dictionary, is_a: bool) -> void:
	if state.is_empty() or _checked:
		return
	if bool(state.get("full_reveal", false)):
		_leak = true
		_finish()
		return
	if not is_a or _rounds < ROUNDS_BEFORE_CHECK:
		return
	_checked = true
	_systems_seen = (state.get("systems", []) as Array).size()
	for s in state.get("systems", []):
		if int((s as Dictionary).get("owner_id", -2)) == _b_id:
			_saw_enemy_system = true
	_log.append("after %d rounds A sees %d systems, none owned by B: %s" % [
		_rounds, _systems_seen, not _saw_enemy_system])
	_finish()


func _finish() -> void:
	var ok: bool = _checked and not _leak and not _saw_enemy_system and _systems_seen > 0
	var detail := "%d systems visible to A, opponent's stars filtered out" % _systems_seen
	if _leak:
		detail = "a running game handed out a REVEALED state — the stage-3 exception is too wide"
	elif not _checked:
		detail = "never sampled a running state"
	elif _saw_enemy_system:
		detail = "A already sees B's systems — nothing is being filtered, the control is void"
	elif _systems_seen <= 0:
		detail = "A sees no systems at all; the sample is not meaningful"
	_report(ok, detail)


func _report(ok: bool, detail: String) -> void:
	if _done:
		return
	for l in _log:
		print("[rev]   ", l)
	print("[rev] RESULT %s — a running game stays fog-filtered — %s" % [
		"PASS" if ok else "FAIL", detail])
	_done = true
	quit(0 if ok else 1)
