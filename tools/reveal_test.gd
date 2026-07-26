extends SceneTree

## Fog stays on while the game runs (FUT-48 stage 3, SC-08 — positive control over the wire).
##
## Stage 3 carves an exception into `serialize_for_player()`, the function whose entire job is to
## filter: the fog lifts for a player who is out, and for everyone once the game ends. The dangerous
## direction of such an exception is that it is too WIDE, so this guards exactly that against a real
## server: while two humans are playing, neither may receive a revealed state, and A must not
## receive B's systems.
##
## Then the other direction, over the same wire: a ONE-player conquest game ends on its first
## resolution (last player standing), which makes the endgame broadcast in `_on_game_over` reachable
## without anyone having to conquer anything. Doubles as the regression test for #62 — that game used
## to run forever, because a typed-array bug left the only player without a starting system, so it was
## eliminated at once and "exactly one survivor" could never be true again.
##
## The elimination door (a player knocked out while others play on) stays with the unit test in
## `stats_snapshot_test.gd`, which can set `is_eliminated` on a hand-built board; that test also
## checks WHAT the reveal contains — the map, but not other players' standing orders, fog memory or
## AI tactics.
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
# Phase B: the solo game that actually ends
var _c: WebSocketPeer
var _solo_created := false
var _solo_rounds := 0
var _end_reveal := false
var _end_systems := 0
var _solo_owned := 0
var _game_over := false
var _done := false
var _log: Array[String] = []
var _t0 := Time.get_ticks_msec()


func _init() -> void:
	_a = WebSocketPeer.new()
	_b = WebSocketPeer.new()
	_c = WebSocketPeer.new()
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
	if _checked and not _solo_created and _c.get_ready_state() == WebSocketPeer.STATE_OPEN:
		_solo_created = true
		_send(_c, {"type": "create_game", "protocol": ShipTypes.PROTOCOL_VERSION,
			"player_name": "RevealSolo",
			"settings": {"max_players": 1, "slots": [{"type": "human"}],
				"galaxy_size": "small", "victory": "conquest", "public": false,
				"fow": true, "seed": 626262}})
	_c.poll()
	_drain(_a, true)
	_drain(_b, false)
	_drain_solo()
	if not _done and Time.get_ticks_msec() - _t0 > 90000:
		# Name the phase: a solo game that was created but never declared a winner is #62 returning,
		# and "timed out" alone would send the next reader looking in the wrong place.
		if _solo_created and not _game_over:
			_report(false, "#62: the one-player conquest game never ended (%d rounds resolved, %d systems owned at start)"
				% [_solo_rounds, _solo_owned])
		else:
			_report(false, "timed out after %d rounds in the running game" % _rounds)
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
	# The running game has shown what it can; start the solo game that actually ends.
	if _c.connect_to_url("ws://127.0.0.1:7778") != OK:
		_report(false, "client C could not connect")
	_systems_seen = (state.get("systems", []) as Array).size()
	for s in state.get("systems", []):
		if int((s as Dictionary).get("owner_id", -2)) == _b_id:
			_saw_enemy_system = true
	_log.append("running game: after %d rounds A sees %d systems, none owned by B: %s" % [
		_rounds, _systems_seen, not _saw_enemy_system])


## Phase B — one human, conquest: the game ends the moment the first round resolves.
func _drain_solo() -> void:
	if _c.get_ready_state() != WebSocketPeer.STATE_OPEN:
		return
	while _c.get_available_packet_count() > 0:
		var msg = JSON.parse_string(_c.get_packet().get_string_from_utf8())
		if typeof(msg) != TYPE_DICTIONARY:
			continue
		var mtype := str(msg.get("type", ""))
		if mtype == "error":
			print("[rev] solo server error: %s" % msg.get("message", ""))
			continue
		match mtype:
			"game_joined":
				_send(_c, {"type": "start_game"})
			"game_started":
				# #62 regression: the only player must actually OWN a star. It used to own none,
				# which is exactly why the game could never end.
				for sy in (msg.get("state", {}) as Dictionary).get("systems", []):
					if int((sy as Dictionary).get("owner_id", -2)) == 0:
						_solo_owned += 1
				_send(_c, {"type": "end_turn"})
			"game_state_update", "turn_resolved":
				var st: Dictionary = msg.get("state", {})
				if bool(st.get("full_reveal", false)):
					_end_reveal = true
					_end_systems = maxi(_end_systems, (st.get("systems", []) as Array).size())
				if mtype == "turn_resolved":
					_solo_rounds += 1
					if not _game_over and _solo_rounds < 5:
						_send(_c, {"type": "end_turn"})
			"game_over":
				_game_over = true
				_log.append("solo game: over after %d rounds, %d owned at start, revealed %d systems" % [
					_solo_rounds, _solo_owned, _end_systems])
				_finish()


func _finish() -> void:
	var ok: bool = _checked and not _leak and not _saw_enemy_system and _systems_seen > 0 \
		and _game_over and _solo_owned > 0 and _end_reveal and _end_systems > 0
	var detail := "running game filtered to %d systems; solo game ended and revealed %d" % [
		_systems_seen, _end_systems]
	if _leak:
		detail = "a running game handed out a REVEALED state — the stage-3 exception is too wide"
	elif not _checked:
		detail = "never sampled a running state"
	elif _saw_enemy_system:
		detail = "A already sees B's systems — nothing is being filtered, the control is void"
	elif _systems_seen <= 0:
		detail = "A sees no systems at all; the sample is not meaningful"
	elif _solo_owned <= 0:
		detail = "#62: the only player of a solo game owns no system — it can never end"
	elif not _game_over:
		detail = "#62: a one-player conquest game never declared a winner"
	elif not _end_reveal:
		detail = "the game ended but no unfiltered state was broadcast"
	_report(ok, detail)


func _report(ok: bool, detail: String) -> void:
	if _done:
		return
	for l in _log:
		print("[rev]   ", l)
	print("[rev] RESULT %s — fog stays on while playing, lifts at the end — %s" % [
		"PASS" if ok else "FAIL", detail])
	_done = true
	quit(0 if ok else 1)
