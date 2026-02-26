extends Node

## FUT-22 – Godot Headless Server Entry Point
##
## Start with:  godot --headless --main-pack server.pck
## Or directly: godot --headless scripts/server_main.gd  (for development)
##
## Manages the WebSocket server, lobby (waiting for players to join),
## and dispatches messages to the active GameSession.

const PORT: int = 7777
const MAX_PENDING_CONNECTIONS: int = 8

var _server: WebSocketMultiplayerPeer = WebSocketMultiplayerPeer.new()

# game_code -> GameSession
var _sessions: Dictionary = {}

# peer_id -> {game_code, player_id, token}
var _peer_map: Dictionary = {}


func _ready() -> void:
	var err = _server.create_server(PORT)
	if err != OK:
		push_error("Server: failed to start on port %d (error %d)" % [PORT, err])
		get_tree().quit(1)
		return
	print("Server: listening on port %d" % PORT)
	multiplayer.multiplayer_peer = _server
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)


func _process(_delta: float) -> void:
	# Poll must be called every frame so the peer processes incoming data
	_server.poll()


# ── Peer lifecycle ─────────────────────────────────────────────────────────────

func _on_peer_connected(peer_id: int) -> void:
	print("Server: peer %d connected" % peer_id)


func _on_peer_disconnected(peer_id: int) -> void:
	print("Server: peer %d disconnected" % peer_id)
	if _peer_map.has(peer_id):
		var info = _peer_map[peer_id]
		_peer_map.erase(peer_id)
		if _sessions.has(info["game_code"]):
			_sessions[info["game_code"]].on_player_disconnected(info["player_id"])


# ── Message routing ────────────────────────────────────────────────────────────

## Called by GameSession or NetworkClient via RPC — raw JSON string from a peer.
@rpc("any_peer", "reliable")
func receive_message(json_string: String) -> void:
	var peer_id = multiplayer.get_remote_sender_id()
	var data = JSON.parse_string(json_string)
	if data == null:
		push_warning("Server: invalid JSON from peer %d" % peer_id)
		return
	_dispatch(peer_id, data)


func _dispatch(peer_id: int, data: Dictionary) -> void:
	var msg_type: String = data.get("type", "")
	match msg_type:
		"create_game":
			_handle_create_game(peer_id, data)
		"join_game":
			_handle_join_game(peer_id, data)
		"reconnect":
			_handle_reconnect(peer_id, data)
		_:
			# Route to the session this peer belongs to
			if _peer_map.has(peer_id):
				var code = _peer_map[peer_id]["game_code"]
				if _sessions.has(code):
					_sessions[code].handle_message(peer_id, data)
			else:
				_send(peer_id, {"type": "error", "message": "not in a game"})


# ── Lobby handlers ─────────────────────────────────────────────────────────────

func _handle_create_game(peer_id: int, data: Dictionary) -> void:
	var player_name: String = data.get("player_name", "Player")
	var settings: Dictionary = data.get("settings", {})

	var code = _generate_game_code()
	var session = GameSession.new()
	session.init(code, self)
	add_child(session)
	_sessions[code] = session

	var token = session.add_player(peer_id, player_name, false, settings)
	_peer_map[peer_id] = {"game_code": code, "player_id": 0, "token": token}

	_send(peer_id, {
		"type": "game_joined",
		"player_id": 0,
		"token": token,
		"game_code": code,
	})
	print("Server: game %s created by peer %d (%s)" % [code, peer_id, player_name])


func _handle_join_game(peer_id: int, data: Dictionary) -> void:
	var code: String = data.get("game_code", "").to_upper()
	var player_name: String = data.get("player_name", "Player")

	if not _sessions.has(code):
		_send(peer_id, {"type": "error", "message": "game not found"})
		return

	var session: GameSession = _sessions[code]
	var result = session.join_player(peer_id, player_name)
	if result.has("error"):
		_send(peer_id, {"type": "error", "message": result["error"]})
		return

	var player_id: int = result["player_id"]
	var token: String = result["token"]
	_peer_map[peer_id] = {"game_code": code, "player_id": player_id, "token": token}

	_send(peer_id, {
		"type": "game_joined",
		"player_id": player_id,
		"token": token,
		"game_code": code,
	})
	print("Server: peer %d (%s) joined game %s as player %d" % [peer_id, player_name, code, player_id])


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
	_send(peer_id, {"type": "error", "message": "token not found"})


# ── Helpers ────────────────────────────────────────────────────────────────────

## Send a Dictionary as JSON to a specific peer.
func send_to_peer(peer_id: int, data: Dictionary) -> void:
	_send(peer_id, data)


func _send(peer_id: int, data: Dictionary) -> void:
	var json = JSON.stringify(data)
	rpc_id(peer_id, "receive_message", json)


## Generate a unique 4-letter uppercase game code.
func _generate_game_code() -> String:
	const CHARS = "ABCDEFGHJKLMNPQRSTUVWXYZ"  # No I/O to avoid confusion
	var code = ""
	while true:
		code = ""
		for i in range(4):
			code += CHARS[randi() % CHARS.length()]
		if not _sessions.has(code):
			break
	return code
