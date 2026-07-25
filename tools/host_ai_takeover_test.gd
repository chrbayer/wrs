extends SceneTree

## Regression test for a bug found live on the production server 2026-07-24: once the HOST (slot 0)
## fell through the reconnect window and AI took over permanently, there was no way back in —
## reconnect_player() flatly refuses an ai_permanent slot (token is dead), and join_player()'s
## fresh-join slot search started at slot 1 (to stop a stranger grabbing the host identity while the
## host is still genuinely reconnectable) — which also made slot 0's ai_permanent-reclaim branch
## unreachable, unlike every other slot. The host was locked out until a full server restart, which
## silently drops ai_permanent since resume_from_save() doesn't persist it. Fixed by extending the
## same ai_permanent-reclaim check slots 1+ already had to slot 0 as well.
##
## Needs a SECOND human in the game to actually reach ai_permanent: on_player_disconnected() clears
## all reconnect timers outright when NO human is left connected (a deliberate, separate feature —
## a lone player's own solo game shouldn't AI-takeover their own seat just because they went
## offline). So this drives THREE sequential/concurrent connections against a dedicated server (own
## port, fast --reconnect-timeout): A creates a 2-human game and is the host (slot 0); C joins as
## the second human and stays connected throughout, keeping the game "alive" for A's reconnect
## timer to actually run; A starts the game, then disconnects cleanly (a normal close — this test is
## about the AI-takeover aftermath, not about detecting the disconnect itself, so it doesn't need
## the heartbeat path). Once the reconnect window elapses (ai_permanent is now true for slot 0), a
## fourth, fresh connection B (no token) joins the same game code and must land on player_id 0
## instead of "no open slots".

var _a: WebSocketPeer
var _c: WebSocketPeer
var _b: WebSocketPeer
var _phase := "connect_ac"
var _t0: int = Time.get_ticks_msec()
var _port := 7778
var _reconnect_timeout := 1.0
var _game_code := ""
var _wait_until_ms: int = 0
var _a_open := false
var _c_open := false
var _a_started := false
var _reclaim_pid := -1


func _init() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--port="):
			_port = int(arg.substr("--port=".length()))
		elif arg.begins_with("--reconnect-timeout="):
			_reconnect_timeout = float(arg.substr("--reconnect-timeout=".length()))
	_a = WebSocketPeer.new()
	_c = WebSocketPeer.new()
	if _a.connect_to_url("ws://127.0.0.1:%d" % _port) != OK or _c.connect_to_url("ws://127.0.0.1:%d" % _port) != OK:
		print("[hat] connect failed")
		quit(1)


func _process(_d: float) -> bool:
	if _phase == "disconnected_waiting":
		_c.poll()  # keep C's connection alive/serviced while we wait
		if Time.get_ticks_msec() >= _wait_until_ms:
			_phase = "connect_b"
			_t0 = Time.get_ticks_msec()
			_b = WebSocketPeer.new()
			if _b.connect_to_url("ws://127.0.0.1:%d" % _port) != OK:
				_report(false, "connect B failed")
				return true
		return _timed_out()

	if _phase == "connect_ac":
		_a.poll()
		_c.poll()
		if not _a_open and _a.get_ready_state() == WebSocketPeer.STATE_OPEN:
			_a_open = true
			_a.send_text(JSON.stringify({
				"type": "create_game", "protocol": ShipTypes.PROTOCOL_VERSION,
				"player_name": "HostA",
				"settings": {"max_players": 2,
					"slots": [{"type": "human"}, {"type": "human"}],
					"galaxy_size": "small", "victory": "dom60", "public": false},
			}))
		if not _c_open and _c.get_ready_state() == WebSocketPeer.STATE_OPEN:
			_c_open = true
		_drain(_a, "a")
		_drain(_c, "c")
		return _timed_out()

	if _phase == "closing":
		_a.poll()
		_c.poll()
		_drain(_c, "c")
		if _a.get_ready_state() == WebSocketPeer.STATE_CLOSED:
			_phase = "disconnected_waiting"
			# Server needs the disconnect to register (on_player_disconnected → reconnect timer
			# start) plus the full reconnect window to elapse before AI-permanent takeover fires.
			_wait_until_ms = Time.get_ticks_msec() + int((_reconnect_timeout + 1.5) * 1000.0)
		return _timed_out()

	if _phase == "connect_b" or _phase == "joining_b":
		_b.poll()
		if _phase == "connect_b" and _b.get_ready_state() == WebSocketPeer.STATE_OPEN:
			_phase = "joining_b"
			_b.send_text(JSON.stringify({
				"type": "join_game", "protocol": ShipTypes.PROTOCOL_VERSION,
				# #59: reclaim under the SAME name the slot already carries. The uniqueness check used
				# to compare against a list that still held this very slot's name, so rejoining as
				# yourself collided with yourself and came back as "HostA 2".
				"game_code": _game_code, "player_name": "HostA",
			}))
		if _drain(_b, "b"):
			return true
		return _timed_out()

	return _timed_out()


## Reads and dispatches all pending packets on `ws`. Returns true if the test finished (reported).
func _drain(ws: WebSocketPeer, who: String) -> bool:
	while ws.get_available_packet_count() > 0:
		var msg = JSON.parse_string(ws.get_packet().get_string_from_utf8())
		if typeof(msg) == TYPE_DICTIONARY and _handle_msg(who, msg):
			return true
	return false


func _handle_msg(who: String, msg: Dictionary) -> bool:
	var mtype := str(msg.get("type", ""))
	if who == "a" and mtype == "game_joined" and _game_code == "":
		_game_code = str(msg.get("game_code", ""))
		_c.send_text(JSON.stringify({
			"type": "join_game", "protocol": ShipTypes.PROTOCOL_VERSION,
			"game_code": _game_code, "player_name": "CoPlayerC",
		}))
	elif who == "c" and mtype == "game_joined":
		_a.send_text(JSON.stringify({"type": "start_game"}))
	elif who == "a" and mtype == "game_started" and not _a_started:
		_a_started = true
		# Host is now IN_PROGRESS as player 0, and C is a second connected human keeping the
		# reconnect timer alive — disconnect A cleanly to trigger the reconnect-timeout →
		# AI-permanent-takeover path under test.
		_phase = "closing"
		_a.close()
	elif who == "b" and mtype == "game_joined":
		_reclaim_pid = int(msg.get("player_id", -1))
		if _reclaim_pid != 0:
			_report(false, "reclaim join_game returned player_id=%d (expected 0, the host slot)" % _reclaim_pid)
			return true
		return false  # wait for game_started to see the name the slot actually ended up with
	elif who == "b" and mtype == "game_started":
		var pname := ""
		for p in (msg.get("state", {}) as Dictionary).get("players", []):
			if int((p as Dictionary).get("id", -1)) == 0:
				pname = str((p as Dictionary).get("player_name", ""))
				break
		_report(_reclaim_pid == 0 and pname == "HostA",
			"reclaimed slot %d, name '%s' (expected slot 0 as 'HostA', not a self-collision suffix)"
				% [_reclaim_pid, pname])
		return true
	elif mtype == "error":
		_report(false, "server error to %s in phase %s: %s" % [who, _phase, msg.get("message", "")])
		return true
	return false


func _timed_out() -> bool:
	if (Time.get_ticks_msec() - _t0) / 1000.0 > 20.0:
		_report(false, "TIMEOUT in phase %s" % _phase)
		return true
	return false


func _report(ok: bool, detail: String) -> void:
	print("[hat] RESULT %s — host ai-takeover reclaim — %s" % ["PASS" if ok else "FAIL", detail])
	quit(0 if ok else 1)
