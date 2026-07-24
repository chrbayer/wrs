extends SceneTree

## Heartbeat regression test — a peer that stops replying to server pings (simulating a silently
## dropped connection: backgrounded/killed browser tab, network black-holed with no clean close or
## TCP reset) must be detected and dropped by the server within its configured heartbeat timeout,
## and that drop must reach GameSession.on_player_disconnected() so the existing reconnect/AI-
## takeover/abandon-timer machinery engages — exactly as if the peer had disconnected normally.
##
## Requires a server started with a short heartbeat window (run_mp_test.sh's "heartbeat" scenario
## starts its own dedicated server on a separate port for this, since the other scenarios share one
## server running the production defaults). Usage: --port=<port> --timeout=<heartbeat_timeout_sec>

var _ws: WebSocketPeer
var _phase := "connect"
var _t0: int = Time.get_ticks_msec()
var _pings_seen := 0
var _port := 7778
var _heartbeat_timeout := 3.0

func _init() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--port="):
			_port = int(a.substr("--port=".length()))
		elif a.begins_with("--timeout="):
			_heartbeat_timeout = float(a.substr("--timeout=".length()))
	_ws = WebSocketPeer.new()
	if _ws.connect_to_url("ws://127.0.0.1:%d" % _port) != OK:
		print("[hb] connect failed")
		quit(1)

func _process(_d: float) -> bool:
	_ws.poll()
	if _ws.get_ready_state() == WebSocketPeer.STATE_OPEN and _phase == "connect":
		_phase = "creating"
		_ws.send_text(JSON.stringify({
			"type": "create_game", "protocol": ShipTypes.PROTOCOL_VERSION,
			"player_name": "HeartbeatTest",
			"settings": {"max_players": 2,
				"slots": [{"type": "human"}, {"type": "ai", "tactic": Player.AiTactic.BALANCED}],
				"galaxy_size": "small", "victory": "dom60", "public": false},
		}))
	while _ws.get_available_packet_count() > 0:
		var msg = JSON.parse_string(_ws.get_packet().get_string_from_utf8())
		if typeof(msg) != TYPE_DICTIONARY:
			continue
		match str(msg.get("type", "")):
			"game_joined":
				_ws.send_text(JSON.stringify({"type": "start_game"}))
			"ping":
				# The one thing under test: deliberately never reply with "pong".
				_pings_seen += 1
			"error":
				_report(false, "server error: %s" % msg.get("message", ""))
				return true

	if _ws.get_ready_state() == WebSocketPeer.STATE_CLOSED:
		var elapsed := (Time.get_ticks_msec() - _t0) / 1000.0
		# The server must have actually waited for (roughly) the configured timeout — closing
		# instantly would mean the ping/pong exchange isn't gating the drop at all.
		var ok := _pings_seen >= 1 and elapsed >= _heartbeat_timeout * 0.5
		_report(ok, "closed by server after %.1fs (heartbeat_timeout=%.1fs), pings_seen=%d" % [
			elapsed, _heartbeat_timeout, _pings_seen])
		return true

	if (Time.get_ticks_msec() - _t0) / 1000.0 > _heartbeat_timeout + 15.0:
		_report(false, "TIMEOUT — server never closed the unresponsive peer (pings_seen=%d)" % _pings_seen)
		return true
	return false


func _report(ok: bool, detail: String) -> void:
	print("[hb] RESULT %s — heartbeat — %s" % ["PASS" if ok else "FAIL", detail])
