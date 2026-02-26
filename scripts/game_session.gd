extends Node
class_name GameSession

## FUT-22 – One active game session on the server.
##
## Manages the player list, turn state, order collection, and round resolution.
## The session is owned by ServerMain and lives as a child node.

enum SessionState { LOBBY, IN_PROGRESS, FINISHED }

var game_code: String = ""
var state: SessionState = SessionState.LOBBY

# Array of { peer_id, player_id, player_name, token, is_ai, disconnected, orders_submitted }
var _players: Array = []

# player_id -> pending orders for current turn (Dictionary)
var _pending_orders: Dictionary = {}

# Actual game logic node (instantiated when game starts)
var _game: Node = null

# Back-reference to ServerMain for sending messages
var _server: Node = null

# Maximum players (set from create_game settings)
var _max_players: int = 4


func init(code: String, server: Node) -> void:
	game_code = code
	_server = server


# ── Player management ──────────────────────────────────────────────────────────

## Add the host player (player_id = 0). Returns session token.
func add_player(peer_id: int, player_name: String, is_ai: bool, settings: Dictionary) -> String:
	_max_players = settings.get("max_players", 4)
	var token = _generate_token()
	_players.append({
		"peer_id": peer_id,
		"player_id": 0,
		"player_name": player_name,
		"token": token,
		"is_ai": is_ai,
		"disconnected": false,
		"orders_submitted": false,
	})
	_broadcast_lobby_state()
	return token


## Add a joining player. Returns {"player_id", "token"} or {"error"}.
func join_player(peer_id: int, player_name: String) -> Dictionary:
	if state != SessionState.LOBBY:
		return {"error": "game already started"}
	if _players.size() >= _max_players:
		return {"error": "game is full"}

	var player_id = _players.size()
	var token = _generate_token()
	_players.append({
		"peer_id": peer_id,
		"player_id": player_id,
		"player_name": player_name,
		"token": token,
		"is_ai": false,
		"disconnected": false,
		"orders_submitted": false,
	})
	_broadcast_lobby_state()
	return {"player_id": player_id, "token": token}


## Handle peer disconnect: mark disconnected, AI takeover if game running.
func on_player_disconnected(player_id: int) -> void:
	var entry = _find_player(player_id)
	if entry == null:
		return
	entry["disconnected"] = true
	_broadcast({"type": "player_disconnected", "player_id": player_id, "ai_takeover": state == SessionState.IN_PROGRESS})
	if state == SessionState.IN_PROGRESS:
		# Auto-submit orders for the disconnected player (empty = no action)
		if not entry["orders_submitted"]:
			_pending_orders[player_id] = {}
			entry["orders_submitted"] = true
			_try_resolve_turn()


## Reconnect a player by token. Returns {"player_id"} or {}.
func reconnect_player(peer_id: int, token: String) -> Dictionary:
	for entry in _players:
		if entry["token"] == token:
			entry["peer_id"] = peer_id
			entry["disconnected"] = false
			_broadcast({"type": "player_reconnected", "player_id": entry["player_id"]})
			# Send current game state to the reconnected player
			if _game != null:
				var state_data = GameStateSerializer.serialize_for_player(_game, entry["player_id"])
				_send_to_player(entry["player_id"], {"type": "game_state_update", "state": state_data})
			return {"player_id": entry["player_id"]}
	return {}


# ── Message handling ───────────────────────────────────────────────────────────

func handle_message(peer_id: int, data: Dictionary) -> void:
	var player_id = _peer_id_to_player_id(peer_id)
	if player_id < 0:
		return
	var msg_type: String = data.get("type", "")
	match msg_type:
		"start_game":
			_handle_start_game(player_id, data)
		"set_production":
			_queue_order(player_id, data)
		"send_fleet":
			_queue_order(player_id, data)
		"end_turn":
			_handle_end_turn(player_id)
		_:
			push_warning("GameSession %s: unknown message type '%s'" % [game_code, msg_type])


func _handle_start_game(player_id: int, data: Dictionary) -> void:
	if player_id != 0:
		return  # Only host can start
	if state != SessionState.LOBBY:
		return
	state = SessionState.IN_PROGRESS
	# Game logic instantiation is deferred to a future implementation step
	# (full main.gd headless integration). For now, broadcast start signal.
	_broadcast({"type": "game_started", "game_code": game_code})
	print("GameSession %s: game started" % game_code)


func _queue_order(player_id: int, order: Dictionary) -> void:
	if state != SessionState.IN_PROGRESS:
		return
	if not _pending_orders.has(player_id):
		_pending_orders[player_id] = {"orders": []}
	_pending_orders[player_id]["orders"].append(order)


func _handle_end_turn(player_id: int) -> void:
	if state != SessionState.IN_PROGRESS:
		return
	var entry = _find_player(player_id)
	if entry == null or entry["orders_submitted"]:
		return
	entry["orders_submitted"] = true
	if not _pending_orders.has(player_id):
		_pending_orders[player_id] = {"orders": []}

	var ready = _get_submitted_player_ids()
	var missing = _get_missing_player_ids()
	_broadcast({
		"type": "waiting_for_players",
		"ready": ready,
		"missing": missing,
	})
	_try_resolve_turn()


# ── Turn resolution ────────────────────────────────────────────────────────────

func _try_resolve_turn() -> void:
	# Check if all human (non-disconnected) players have submitted
	for entry in _players:
		if not entry["is_ai"] and not entry["disconnected"] and not entry["orders_submitted"]:
			return
	_resolve_turn()


func _resolve_turn() -> void:
	# Full game-logic resolution will be wired in a later implementation step
	# (requires main.gd logic to be callable headlessly).
	# For now: reset submission flags and broadcast turn end.
	for entry in _players:
		entry["orders_submitted"] = false
	_pending_orders.clear()
	_broadcast({"type": "turn_resolved"})
	print("GameSession %s: turn resolved" % game_code)


# ── Broadcast helpers ──────────────────────────────────────────────────────────

func _broadcast(data: Dictionary) -> void:
	for entry in _players:
		if not entry["disconnected"]:
			_server.send_to_peer(entry["peer_id"], data)


func _send_to_player(player_id: int, data: Dictionary) -> void:
	var entry = _find_player(player_id)
	if entry and not entry["disconnected"]:
		_server.send_to_peer(entry["peer_id"], data)


func _broadcast_lobby_state() -> void:
	var player_list: Array = []
	for entry in _players:
		player_list.append({"player_id": entry["player_id"], "player_name": entry["player_name"], "is_ai": entry["is_ai"]})
	_broadcast({"type": "lobby_state", "players": player_list, "game_code": game_code})


# ── Utilities ──────────────────────────────────────────────────────────────────

func _find_player(player_id: int) -> Variant:
	for entry in _players:
		if entry["player_id"] == player_id:
			return entry
	return null


func _peer_id_to_player_id(peer_id: int) -> int:
	for entry in _players:
		if entry["peer_id"] == peer_id:
			return entry["player_id"]
	return -1


func _get_submitted_player_ids() -> Array:
	var result: Array = []
	for entry in _players:
		if entry["orders_submitted"]:
			result.append(entry["player_id"])
	return result


func _get_missing_player_ids() -> Array:
	var result: Array = []
	for entry in _players:
		if not entry["is_ai"] and not entry["disconnected"] and not entry["orders_submitted"]:
			result.append(entry["player_id"])
	return result


func _generate_token() -> String:
	var bytes = PackedByteArray()
	for i in range(16):
		bytes.append(randi() % 256)
	return bytes.hex_encode()
