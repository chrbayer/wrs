extends Node

## FUT-22 – Godot Headless Server Entry Point
##
## Uses raw WebSocket (TCPServer + one WebSocketPeer per connection) + JSON protocol.
## This matches network_client.gd, which also uses WebSocketPeer + JSON directly.
## (WebSocketMultiplayerPeer + RPC would use an incompatible Godot-internal protocol.)
##
## Start with:  godot --headless -- --server
## Or for dev:  godot --headless res://scripts/server_main.gd

const DEFAULT_PORT: int = 7778
const DEFAULT_ABANDON_TIMEOUT_SEC: float = ShipTypes.ABANDON_TIMEOUT_SEC_DEFAULT
const DEFAULT_RECONNECT_TIMEOUT_SEC: float = 60.0
const DEFAULT_INACTIVITY_TIMEOUT_SEC: float = 0.0
const DEFAULT_TOKEN_EXPIRY_SEC: float = 0.0  # 0 = disabled
# FUT-25: public lobby timeouts — how long a public lobby waits for players before closing.
# Private lobbies have no timeout. Real-time: 30 min; slow-mode: 7 days.
const DEFAULT_LOBBY_TIMEOUT_PUBLIC_SEC: float = ShipTypes.LOBBY_TIMEOUT_PUBLIC_SEC
const DEFAULT_LOBBY_TIMEOUT_PUBLIC_SLOW_SEC: float = ShipTypes.LOBBY_TIMEOUT_PUBLIC_SLOW_SEC
const MAX_FAILED_ATTEMPTS: int = 10
const ATTEMPT_WINDOW_SEC: float = 60.0
const DEFAULT_HEARTBEAT_INTERVAL_SEC: float = ShipTypes.HEARTBEAT_INTERVAL_SEC_DEFAULT
const DEFAULT_HEARTBEAT_TIMEOUT_SEC: float = ShipTypes.HEARTBEAT_TIMEOUT_SEC_DEFAULT

var _tcp_server: TCPServer = TCPServer.new()
var _next_peer_id: int = 1
var _port: int = DEFAULT_PORT
var _abandon_timeout_sec: float = DEFAULT_ABANDON_TIMEOUT_SEC
var _reconnect_timeout_sec: float = DEFAULT_RECONNECT_TIMEOUT_SEC
var _inactivity_timeout_sec: float = DEFAULT_INACTIVITY_TIMEOUT_SEC
var _token_expiry_sec: float = DEFAULT_TOKEN_EXPIRY_SEC
var _lobby_timeout_public_sec: float = DEFAULT_LOBBY_TIMEOUT_PUBLIC_SEC
var _lobby_timeout_public_slow_sec: float = DEFAULT_LOBBY_TIMEOUT_PUBLIC_SLOW_SEC
var _heartbeat_interval_sec: float = DEFAULT_HEARTBEAT_INTERVAL_SEC
var _heartbeat_timeout_sec: float = DEFAULT_HEARTBEAT_TIMEOUT_SEC
var _tls_cert_path: String = ""
var _tls_key_path: String = ""
var _tls_options: TLSOptions = null
var _max_sessions: int = 0   # 0 = unlimited

# peer_id -> WebSocketPeer
var _peers: Dictionary = {}
# peer_id -> "connecting" | "open"
var _peer_states: Dictionary = {}
# peer_id -> {tls: StreamPeerTLS, since: int} awaiting TLS handshake completion.
# Only populated when _tls_options != null. Plain-WS clients fail here and are dropped.
var _pending_tls: Dictionary = {}
const TLS_HANDSHAKE_TIMEOUT_FRAMES: int = 300  # ~5 s at 60 fps

# Heartbeat: a socket that never reaches STATE_CLOSED (backgrounded/killed browser tab, network
# black-holed with no clean close/RST) would otherwise sit in _peers as "open" forever — none of the
# reconnect/abandon timers in game_session.gd ever start, since on_player_disconnected() is only ever
# called from the STATE_CLOSED path. peer_id -> Unix timestamp.
var _peer_last_ping_sent: Dictionary = {}
var _peer_last_pong: Dictionary = {}

# game_code -> GameSession
var _sessions: Dictionary = {}
# peer_id -> {game_code, player_id, token}
var _peer_map: Dictionary = {}
# ip -> Array[float] (timestamps of failed auth attempts)
var _failed_attempts: Dictionary = {}
# peer_id -> ip_string
var _peer_ips: Dictionary = {}
# FUT-25: ip -> float Unix timestamp of last list_games request (for cooldown)
var _list_games_cooldowns: Dictionary = {}


func _ready() -> void:
	# Cap the headless main loop. Without it the SceneTree spins _process (the WebSocket pump) at max FPS,
	# burning a full CPU core idle. 60 also matches TLS_HANDSHAKE_TIMEOUT_FRAMES's "~5 s at 60 fps"
	# calibration — uncapped FPS silently made that frame-based timeout fire far too early.
	Engine.max_fps = 60

	# Parse optional CLI arguments.
	# get_cmdline_args()      = args before '--' (or all args if no '--' present)
	# get_cmdline_user_args() = args after  '--' (used by Docker / direct binary calls)
	# Concatenate both so the server works regardless of whether '--' is used.
	var args = OS.get_cmdline_args() + OS.get_cmdline_user_args()
	for i in range(args.size()):
		if args[i].begins_with("--port="):
			_port = int(args[i].split("=")[1])
		elif args[i] == "--port" and i + 1 < args.size():
			_port = int(args[i + 1])
		elif args[i].begins_with("--abandon-timeout="):
			_abandon_timeout_sec = float(args[i].split("=")[1])
		elif args[i] == "--abandon-timeout" and i + 1 < args.size():
			_abandon_timeout_sec = float(args[i + 1])
		elif args[i].begins_with("--reconnect-timeout="):
			_reconnect_timeout_sec = float(args[i].split("=")[1])
		elif args[i] == "--reconnect-timeout" and i + 1 < args.size():
			_reconnect_timeout_sec = float(args[i + 1])
		elif args[i].begins_with("--inactivity-timeout="):
			_inactivity_timeout_sec = float(args[i].split("=")[1])
		elif args[i] == "--inactivity-timeout" and i + 1 < args.size():
			_inactivity_timeout_sec = float(args[i + 1])
		elif args[i].begins_with("--heartbeat-interval="):
			_heartbeat_interval_sec = float(args[i].split("=")[1])
		elif args[i] == "--heartbeat-interval" and i + 1 < args.size():
			_heartbeat_interval_sec = float(args[i + 1])
		elif args[i].begins_with("--heartbeat-timeout="):
			_heartbeat_timeout_sec = float(args[i].split("=")[1])
		elif args[i] == "--heartbeat-timeout" and i + 1 < args.size():
			_heartbeat_timeout_sec = float(args[i + 1])
		elif args[i].begins_with("--tls-cert="):
			_tls_cert_path = args[i].substr(11)
		elif args[i] == "--tls-cert" and i + 1 < args.size():
			_tls_cert_path = args[i + 1]
		elif args[i].begins_with("--tls-key="):
			_tls_key_path = args[i].substr(10)
		elif args[i] == "--tls-key" and i + 1 < args.size():
			_tls_key_path = args[i + 1]
		elif args[i].begins_with("--token-expiry="):
			_token_expiry_sec = float(args[i].split("=")[1])
		elif args[i] == "--token-expiry" and i + 1 < args.size():
			_token_expiry_sec = float(args[i + 1])
		elif args[i].begins_with("--max-sessions="):
			_max_sessions = int(args[i].split("=")[1])
		elif args[i] == "--max-sessions" and i + 1 < args.size():
			_max_sessions = int(args[i + 1])
		elif args[i].begins_with("--lobby-timeout-public="):
			_lobby_timeout_public_sec = float(args[i].split("=")[1])
		elif args[i] == "--lobby-timeout-public" and i + 1 < args.size():
			_lobby_timeout_public_sec = float(args[i + 1])
		elif args[i].begins_with("--lobby-timeout-public-slow="):
			_lobby_timeout_public_slow_sec = float(args[i].split("=")[1])
		elif args[i] == "--lobby-timeout-public-slow" and i + 1 < args.size():
			_lobby_timeout_public_slow_sec = float(args[i + 1])
		# FUT-37 LLM endpoints (--llm-endpoint / --llm-chat-endpoint) are parsed centrally below via
		# LlmConfig.apply_cli_overrides — the SAME parser SP and the sim use.

	# FUT-37: LLM inference endpoints (the llama-server(s) run on a separate LAN host). CLI flags override
	# the env-var defaults LlmConfig reads at load. Precedence: CLI > env > built-in default. Both order
	# stages use the primary; --llm-chat-endpoint sets the prose chat-text author (default :8002).
	LlmConfig.apply_cli_overrides(args)
	# LM-87: probe AFTER the overrides — before them this would test the default endpoint and report
	# on a host nobody asked about. Fire-and-forget: the answer lands long before the first lobby
	# broadcast, and until it does the flag says "no", which is the honest state of an unchecked one.
	await LlmConfig.autodetect_endpoints(self)  # probe localhost :8001/:8002; clear a dead chat endpoint
	await ServerLlmStatus.refresh(self)         # LM-87: after autodetect, which may have changed it
	print("Server: LLM endpoint = %s (chat = %s)" % [
		LlmConfig.ENDPOINT,
		LlmConfig.CHAT_ENDPOINT if LlmConfig.CHAT_ENDPOINT != "" else "(qwen self-author)"])

	if _tls_cert_path != "" and _tls_key_path != "":
		var cert = X509Certificate.new()
		var key = CryptoKey.new()
		if cert.load(_tls_cert_path) == OK and key.load(_tls_key_path) == OK:
			_tls_options = TLSOptions.server(key, cert)
			print("Server: TLS enabled (wss://)")
		else:
			push_error("Server: failed to load TLS cert/key — aborting (will not fall back to plain ws://)")
			get_tree().quit(1)
			return

	var err = _tcp_server.listen(_port)
	if err != OK:
		push_error("Server: failed to listen on port %d (error %d)" % [_port, err])
		get_tree().quit(1)
		return
	var expiry_str = "disabled" if _token_expiry_sec <= 0.0 else "%.0fs" % _token_expiry_sec
	var max_sessions_str = "unlimited" if _max_sessions <= 0 else str(_max_sessions)
	print("Server: listening on port %d (abandon-timeout: %.0fs, reconnect-timeout: %.0fs, inactivity-timeout: %.0fs, heartbeat: %.0fs/%.0fs, token-expiry: %s, max-sessions: %s, lobby-timeout-public: %.0fs/%.0fs)" % [_port, _abandon_timeout_sec, _reconnect_timeout_sec, _inactivity_timeout_sec, _heartbeat_interval_sec, _heartbeat_timeout_sec, expiry_str, max_sessions_str, _lobby_timeout_public_sec, _lobby_timeout_public_slow_sec])
	_restore_sessions()


func _process(_delta: float) -> void:
	# Accept new TCP connections
	while _tcp_server.is_connection_available():
		var stream = _tcp_server.take_connection()
		var peer_id = _next_peer_id
		_next_peer_id += 1
		_peer_ips[peer_id] = stream.get_connected_host()
		if _tls_options != null:
			# TLS mode: start handshake, park peer until handshake completes.
			# accept_stream() returns OK immediately even for plain-WS clients;
			# the actual failure surfaces during polling via get_status().
			var tls := StreamPeerTLS.new()
			if tls.accept_stream(stream, _tls_options) != OK:
				push_warning("Server: could not start TLS for peer %d — dropping" % peer_id)
				tls.disconnect_from_stream()
				_peer_ips.erase(peer_id)
			else:
				_pending_tls[peer_id] = {"tls": tls, "since": Engine.get_process_frames()}
		else:
			var ws := WebSocketPeer.new()
			if ws.accept_stream(stream) != OK:
				push_warning("Server: failed to accept WS stream for peer %d" % peer_id)
				stream.disconnect_from_host()
				_peer_ips.erase(peer_id)
			else:
				_peers[peer_id] = ws
				_peer_states[peer_id] = "connecting"

	# Advance TLS handshakes; promote to WebSocket once the handshake is confirmed.
	# Using if/elif instead of match to avoid GDScript cross-class enum quirks.
	var tls_done: Array = []
	for peer_id in _pending_tls:
		var entry: Dictionary = _pending_tls[peer_id]
		var tls: StreamPeerTLS = entry["tls"]
		tls.poll()
		var status: int = tls.get_status()
		if status == StreamPeerTLS.STATUS_CONNECTED:
			var ws := WebSocketPeer.new()
			if ws.accept_stream(tls) != OK:
				push_warning("Server: failed to start WS after TLS for peer %d — dropping" % peer_id)
				tls.disconnect_from_stream()
			else:
				_peers[peer_id] = ws
				_peer_states[peer_id] = "connecting"
			tls_done.append(peer_id)
		elif status == StreamPeerTLS.STATUS_ERROR \
				or status == StreamPeerTLS.STATUS_ERROR_HOSTNAME_MISMATCH \
				or status == StreamPeerTLS.STATUS_DISCONNECTED:
			push_warning("Server: TLS failed for peer %d (status %d) — dropping" % [peer_id, status])
			tls.disconnect_from_stream()
			_peer_ips.erase(peer_id)
			tls_done.append(peer_id)
		elif Engine.get_process_frames() - entry["since"] > TLS_HANDSHAKE_TIMEOUT_FRAMES:
			push_warning("Server: TLS handshake timeout for peer %d — dropping" % peer_id)
			tls.disconnect_from_stream()
			_peer_ips.erase(peer_id)
			tls_done.append(peer_id)
	for peer_id in tls_done:
		_pending_tls.erase(peer_id)

	# Poll all open peers
	var to_remove: Array = []
	var now := Time.get_unix_time_from_system()
	for peer_id in _peers:
		var ws: WebSocketPeer = _peers[peer_id]
		ws.poll()
		match ws.get_ready_state():
			WebSocketPeer.STATE_CONNECTING:
				pass  # WebSocket handshake in progress
			WebSocketPeer.STATE_OPEN:
				if _peer_states[peer_id] == "connecting":
					_peer_states[peer_id] = "open"
					_peer_last_pong[peer_id] = now  # baseline so a fresh peer isn't instantly "stale"
					_on_peer_connected(peer_id)
				while ws.get_available_packet_count() > 0:
					var packet = ws.get_packet()
					var text = packet.get_string_from_utf8()
					var data = JSON.parse_string(text)
					if data != null:
						_dispatch(peer_id, data)
					else:
						push_warning("Server: invalid JSON from peer %d: %s" % [peer_id, text])
				# Heartbeat: ping periodically; a peer that stops answering is dropped explicitly.
				# STATE_CLOSED below only catches a clean close/RST — a silently-dropped connection
				# (backgrounded/killed browser tab, black-holed network) may never reach it on its own,
				# leaving the peer (and its game slot) stuck "connected" forever otherwise.
				if now - _peer_last_pong.get(peer_id, now) >= _heartbeat_timeout_sec:
					push_warning("Server: peer %d timed out (no pong for %.0fs) — dropping" % [
						peer_id, _heartbeat_timeout_sec])
					ws.close()
					to_remove.append(peer_id)
				elif now - _peer_last_ping_sent.get(peer_id, 0.0) >= _heartbeat_interval_sec:
					_peer_last_ping_sent[peer_id] = now
					send_to_peer(peer_id, {"type": "ping"})
			WebSocketPeer.STATE_CLOSING:
				pass  # Let the close handshake finish
			WebSocketPeer.STATE_CLOSED:
				to_remove.append(peer_id)

	for peer_id in to_remove:
		_on_peer_disconnected(peer_id)
		_peers.erase(peer_id)
		_peer_states.erase(peer_id)
		_peer_last_ping_sent.erase(peer_id)
		_peer_last_pong.erase(peer_id)


# ── Peer lifecycle ─────────────────────────────────────────────────────────────

func _on_peer_connected(peer_id: int) -> void:
	if _is_rate_limited(peer_id):
		send_to_peer(peer_id, {"type": "error", "message": "rate limited"})
		kick_peer(peer_id)
		return
	print("Server: peer %d connected" % peer_id)


func _on_session_abandoned(code: String) -> void:
	if _sessions.has(code):
		_sessions[code].queue_free()
		_sessions.erase(code)
	print("Server: session %s abandoned and removed" % code)


func _on_lobby_timed_out(code: String) -> void:
	# Notify all peers waiting in this lobby so they can return to the menu.
	for peer_id in _peer_map:
		if _peer_map[peer_id]["game_code"] == code:
			send_to_peer(peer_id, {"type": "lobby_closed", "reason": "timeout"})
	print("Server: notified lobby %s peers of timeout" % code)


func _on_peer_disconnected(peer_id: int) -> void:
	_peer_ips.erase(peer_id)
	print("Server: peer %d disconnected" % peer_id)
	if _peer_map.has(peer_id):
		var info = _peer_map[peer_id]
		_peer_map.erase(peer_id)
		if _sessions.has(info["game_code"]):
			_sessions[info["game_code"]].on_player_disconnected(info["player_id"])


# ── Message routing ────────────────────────────────────────────────────────────

## NET-13: the session-layer message types that carry the protocol handshake. Every one of them either
## opens a session or queries the server, so checking here covers every way a client can enter — an
## in-session message can only arrive after one of these was accepted.
const _HANDSHAKE_TYPES: Array[String] = ["list_games", "create_game", "join_game", "reconnect", "load_game"]


func _dispatch(peer_id: int, data: Dictionary) -> void:
	var msg_type: String = data.get("type", "")
	# NET-13: reject a mismatched client at the door rather than letting it fail per message. A missing
	# field means a build from before the handshake existed → version 0, which never matches.
	if msg_type in _HANDSHAKE_TYPES:
		var client_proto: int = int(data.get("protocol", 0))
		if client_proto != ShipTypes.PROTOCOL_VERSION:
			# Deliberately no "update the client/server" verdict here — whichever side is BEHIND
			# depends on which number is smaller, which the server can't know for a version it has
			# never seen (a newer client could mean the server itself is the one that's outdated).
			# The client localizes + adds the correct direction (_localize_server_error()).
			send_to_peer(peer_id, {"type": "error", "message":
				"protocol version mismatch: server %d, client %d" % [
					ShipTypes.PROTOCOL_VERSION, client_proto]})
			print("Server: peer %d rejected — protocol %d (server %d)" % [
				peer_id, client_proto, ShipTypes.PROTOCOL_VERSION])
			return
	match msg_type:
		"list_games":
			_handle_list_games(peer_id)
		"create_game":
			_handle_create_game(peer_id, data)
		"join_game":
			_handle_join_game(peer_id, data)
		"reconnect":
			_handle_reconnect(peer_id, data)
		"load_game":
			_handle_load_game(peer_id, data)
		"pong":
			# Heartbeat reply — applies to every connected peer, not just ones already in a game
			# (a peer still sitting in the lobby screen gets pinged too), so it's handled here rather
			# than falling through to the "not in a game" default below.
			_peer_last_pong[peer_id] = Time.get_unix_time_from_system()
		_:
			if _peer_map.has(peer_id):
				var code = _peer_map[peer_id]["game_code"]
				if _sessions.has(code):
					_sessions[code].handle_message(peer_id, data)
			else:
				send_to_peer(peer_id, {"type": "error", "message": "not in a game"})


# ── Lobby handlers ─────────────────────────────────────────────────────────────

## FUT-25: Return the list of all public, non-finished sessions.
## Unauthenticated — no token required. IP-based cooldown: 2 s between requests.
func _handle_list_games(peer_id: int) -> void:
	var ip: String = _peer_ips.get(peer_id, "")
	var now: float = Time.get_unix_time_from_system()
	# Lazy-clean entries older than 60 s
	var stale: Array = []
	for k in _list_games_cooldowns:
		if now - _list_games_cooldowns[k] > 60.0:
			stale.append(k)
	for k in stale:
		_list_games_cooldowns.erase(k)
	# Enforce 2 s cooldown per IP
	if _list_games_cooldowns.has(ip) and now - _list_games_cooldowns[ip] < 2.0:
		send_to_peer(peer_id, {"type": "error", "message": "list_games rate limited"})
		return
	_list_games_cooldowns[ip] = now
	var games: Array = []
	for code in _sessions:
		var session: GameSession = _sessions[code]
		if session._public and session.state == GameSession.SessionState.LOBBY:
			games.append(session.get_public_info())
	send_to_peer(peer_id, {"type": "game_list", "games": games})


func _handle_create_game(peer_id: int, data: Dictionary) -> void:
	if _max_sessions > 0 and _sessions.size() >= _max_sessions:
		send_to_peer(peer_id, {"type": "error", "message": "server full"})
		return

	var player_name: String = data.get("player_name", "Player")
	var settings: Dictionary = data.get("settings", {})

	var code = _generate_game_code()
	var session = GameSession.new()
	session.init(code, self, _abandon_timeout_sec, _reconnect_timeout_sec, _inactivity_timeout_sec, _token_expiry_sec, _lobby_timeout_public_sec, _lobby_timeout_public_slow_sec)
	add_child(session)
	_sessions[code] = session
	session.session_abandoned.connect(_on_session_abandoned.bind(code))
	session.lobby_timed_out.connect(_on_lobby_timed_out.bind(code))

	var token = session.add_player(peer_id, player_name, false, settings)
	_peer_map[peer_id] = {"game_code": code, "player_id": 0, "token": token}

	send_to_peer(peer_id, {
		"type": "game_joined",
		"player_id": 0,
		"token": token,
		"game_code": code,
	})
	print("Server: game %s created by peer %d (%s)" % [code, peer_id, player_name])


func _handle_join_game(peer_id: int, data: Dictionary) -> void:
	var code: String = data.get("game_code", "").to_upper()
	var player_name: String = data.get("player_name", "Player")
	var password: String = data.get("password", "")

	if not _sessions.has(code):
		send_to_peer(peer_id, {"type": "error", "message": "game not found"})
		return

	var session: GameSession = _sessions[code]
	var result = session.join_player(peer_id, player_name, password)
	if result.has("error"):
		if result["error"] in ["wrong password", "password required"]:
			_record_failed_attempt(peer_id)
		send_to_peer(peer_id, {"type": "error", "message": result["error"]})
		return

	var player_id: int = result["player_id"]
	var token: String = result["token"]
	_peer_map[peer_id] = {"game_code": code, "player_id": player_id, "token": token}

	send_to_peer(peer_id, {
		"type": "game_joined",
		"player_id": player_id,
		"token": token,
		"game_code": code,
	})
	print("Server: peer %d (%s) joined game %s as player %d" % [peer_id, player_name, code, player_id])


## Load a previously saved multiplayer game from user://mp_saves/<code>.json.
## Creates a new GameSession from the save and sends game_loaded to the requesting peer
## so the client can immediately follow up with a reconnect message.
func _handle_load_game(peer_id: int, data: Dictionary) -> void:
	if _peer_map.has(peer_id):
		send_to_peer(peer_id, {"type": "error", "message": "already in a game"})
		return

	var code: String = data.get("game_code", "").to_upper()
	if code.length() != 4:
		send_to_peer(peer_id, {"type": "error", "message": "invalid game code"})
		return

	if _sessions.has(code):
		# Session already running in memory (not yet saved/ended).
		# Tell the client to use its stored token to reconnect — same response as
		# after a successful save-load so the lobby's reconnect flow takes over.
		send_to_peer(peer_id, {"type": "game_loaded", "game_code": code})
		return

	var path = "user://mp_saves/%s.json" % code
	if not FileAccess.file_exists(path):
		send_to_peer(peer_id, {"type": "error", "message": "no saved game with code %s" % code})
		return

	var f = FileAccess.open(path, FileAccess.READ)
	if f == null:
		send_to_peer(peer_id, {"type": "error", "message": "could not read save file"})
		return

	var envelope = JSON.parse_string(f.get_as_text())
	if envelope == null:
		send_to_peer(peer_id, {"type": "error", "message": "save file is corrupted"})
		return

	var sv: int = int(envelope.get("save_version", 0))
	if sv > ShipTypes.SAVE_VERSION:
		send_to_peer(peer_id, {"type": "error", "message": "save was created with a newer game version"})
		return

	var session = GameSession.new()
	session.init(code, self, _abandon_timeout_sec, _reconnect_timeout_sec, _inactivity_timeout_sec, _token_expiry_sec, _lobby_timeout_public_sec, _lobby_timeout_public_slow_sec)
	add_child(session)
	_sessions[code] = session
	session.session_abandoned.connect(_on_session_abandoned.bind(code))
	session.lobby_timed_out.connect(_on_lobby_timed_out.bind(code))

	if not session.resume_from_save(envelope):
		session.queue_free()
		_sessions.erase(code)
		send_to_peer(peer_id, {"type": "error", "message": "could not restore saved game"})
		return

	session._password = data.get("settings", {}).get("password", "").strip_edges()
	send_to_peer(peer_id, {"type": "game_loaded", "game_code": code})
	print("Server: game %s loaded from save, peer %d may now reconnect" % [code, peer_id])


func _handle_reconnect(peer_id: int, data: Dictionary) -> void:
	var token: String = data.get("token", "")
	for code in _sessions:
		var session: GameSession = _sessions[code]
		var result = session.reconnect_player(peer_id, token)
		if result.has("player_id"):
			var player_id: int = result["player_id"]
			_peer_map[peer_id] = {"game_code": code, "player_id": player_id, "token": token}
			print("Server: peer %d reconnected to game %s as player %d" % [peer_id, code, player_id])
			return
		elif result.has("error"):
			# Token found in this session but rejected (e.g. expired) — report and stop
			send_to_peer(peer_id, {"type": "error", "message": result["error"]})
			return
	_record_failed_attempt(peer_id)
	send_to_peer(peer_id, {"type": "error", "message": "token not found"})


# ── Send ───────────────────────────────────────────────────────────────────────

## Forcefully close a peer's WebSocket connection (e.g. after inactivity kick).
## The normal _on_peer_disconnected handler fires once the close completes.
func kick_peer(peer_id: int) -> void:
	if _peers.has(peer_id):
		_peers[peer_id].close()


## Send a Dictionary as JSON text to a specific peer.
func send_to_peer(peer_id: int, data: Dictionary) -> void:
	if not _peers.has(peer_id):
		return
	var ws: WebSocketPeer = _peers[peer_id]
	if ws.get_ready_state() != WebSocketPeer.STATE_OPEN:
		return
	ws.send_text(JSON.stringify(data))


# ── Helpers ────────────────────────────────────────────────────────────────────

## Restore sessions saved to user://mp_saves/ from a previous server run.
## Called once at startup after the TCP server begins listening.
func _restore_sessions() -> void:
	var dir = DirAccess.open("user://mp_saves")
	if dir == null:
		return
	dir.list_dir_begin()
	var count := 0
	var file_name := dir.get_next()
	while file_name != "":
		if not dir.current_is_dir() and file_name.ends_with(".json"):
			var code := file_name.get_basename().to_upper()
			var path := "user://mp_saves/%s" % file_name
			var text := FileAccess.get_file_as_string(path)
			var envelope = JSON.parse_string(text)
			if envelope is Dictionary:
				var session := GameSession.new()
				session.init(code, self, _abandon_timeout_sec,
						_reconnect_timeout_sec, _inactivity_timeout_sec,
						_token_expiry_sec, _lobby_timeout_public_sec, _lobby_timeout_public_slow_sec)
				add_child(session)
				_sessions[code] = session
				session.session_abandoned.connect(_on_session_abandoned.bind(code))
				session.lobby_timed_out.connect(_on_lobby_timed_out.bind(code))
				if session.resume_from_save(envelope):
					count += 1
					print("Server: restored session %s" % code)
				else:
					session.queue_free()
					_sessions.erase(code)
		file_name = dir.get_next()
	if count > 0:
		print("Server: %d session(s) restored from saves" % count)


## Generate a unique 4-letter uppercase game code (no I/O to avoid confusion).
func _generate_game_code() -> String:
	const CHARS = "ABCDEFGHJKLMNPQRSTUVWXYZ"
	var code = ""
	while true:
		code = ""
		for i in range(4):
			code += CHARS[randi() % CHARS.length()]
		if not _sessions.has(code):
			break
	return code


func _is_rate_limited(peer_id: int) -> bool:
	var ip = _peer_ips.get(peer_id, "")
	var now = Time.get_unix_time_from_system()
	var attempts: Array = _failed_attempts.get(ip, [])
	attempts = attempts.filter(func(t): return now - t < ATTEMPT_WINDOW_SEC)
	_failed_attempts[ip] = attempts
	return attempts.size() >= MAX_FAILED_ATTEMPTS


func _record_failed_attempt(peer_id: int) -> void:
	var ip = _peer_ips.get(peer_id, "")
	if ip == "":
		return
	if not _failed_attempts.has(ip):
		_failed_attempts[ip] = []
	_failed_attempts[ip].append(Time.get_unix_time_from_system())
