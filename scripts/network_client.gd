extends Node
class_name NetworkClient

## FUT-22 – Client-side WebSocket connection to the game server.
##
## Handles connecting, sending orders, and receiving state updates.
## Emits signals so the UI (main.gd / lobby) can react to server messages.

const DEBUG_NET = false  # Set true for verbose WebSocket debug output

signal connected_to_server()
signal connection_failed()
signal disconnected_from_server()
signal message_received(data: Dictionary)

# Emitted for specific message types (convenience shortcuts for the UI)
signal game_joined(player_id: int, token: String, game_code: String)
signal game_loaded(game_code: String)
signal lobby_state_updated(slots: Array, game_code: String, llm_available: bool)  # LM-87
signal game_started()
signal game_state_updated(state: Dictionary)
signal combat_reports_received(reports: Array)
signal waiting_for_players(ready: Array, missing: Array, slow_mode: bool, deadline_unix: float)
signal game_over(winner_id: int, ally_id: int)  # FUT-44: ally_id = shared-victory partner or -1
signal server_error(message: String)
signal order_rejected(reason: String, order: Dictionary)  # #57
signal player_disconnected(player_id: int, reconnect_timeout: float)
signal player_reconnected(player_id: int)
signal player_ai_takeover(player_id: int)
signal player_self_eliminated()
signal game_list_received(games: Array)
signal lobby_closed(reason: String)
signal chat_message_received(msg: Dictionary)
signal chat_history_received(messages: Array)
signal alliance_event_received(data: Dictionary)

var _peer: WebSocketPeer = WebSocketPeer.new()
var _connected: bool = false
var _connecting: bool = false  # true from connect_to_url until STATE_OPEN or STATE_CLOSED

# Stored for reconnect
var _session_token: String = ""
var _server_url: String = ""


func _process(_delta: float) -> void:
	_peer.poll()
	var ws_state = _peer.get_ready_state()
	match ws_state:
		WebSocketPeer.STATE_OPEN:
			if not _connected:
				_connected = true
				_connecting = false
				if DEBUG_NET:
					print("[Net] Connected to server")
				connected_to_server.emit()
			while _peer.get_available_packet_count() > 0:
				var packet = _peer.get_packet()
				var text = packet.get_string_from_utf8()
				if DEBUG_NET:
					print("[Net] << %s" % text.left(200))
				var data = JSON.parse_string(text)
				if data != null:
					_dispatch(data)
		WebSocketPeer.STATE_CLOSING:
			pass
		WebSocketPeer.STATE_CLOSED:
			if _connected:
				_connected = false
				_connecting = false
				if DEBUG_NET:
					print("[Net] Disconnected from server")
				disconnected_from_server.emit()
			elif _connecting:
				# Never reached STATE_OPEN — connection was refused or timed out
				_connecting = false
				if DEBUG_NET:
					print("[Net] Connection failed")
				connection_failed.emit()


# ── Connection ─────────────────────────────────────────────────────────────────

func connect_to_server(url: String) -> void:
	_server_url = url
	_connecting = true
	# For wss:// skip certificate validation: the server address is manually entered
	# by the host, so MITM is not the threat model. This also covers self-signed certs.
	# For production with a CA-signed cert (e.g. Let's Encrypt), the system trust store
	# would validate correctly — but client_unsafe() still works and keeps things simple.
	var tls_options: TLSOptions = TLSOptions.client_unsafe() if url.begins_with("wss://") else null
	var err = _peer.connect_to_url(url, tls_options)
	if err != OK:
		_connecting = false
		push_error("NetworkClient: failed to connect to %s (error %d)" % [url, err])
		connection_failed.emit()


func reconnect() -> void:
	if _server_url != "" and _session_token != "":
		connect_to_server(_server_url)
		# Token will be sent once connected (via connected_to_server signal handler)


func disconnect_from_server() -> void:
	_peer.close()


func is_connected_to_server() -> bool:
	return _connected


# ── Sending orders ─────────────────────────────────────────────────────────────

func send_create_game(player_name: String, settings: Dictionary) -> void:
	_send({"type": "create_game", "protocol": ShipTypes.PROTOCOL_VERSION,
		"player_name": player_name, "settings": settings})


func send_join_game(game_code: String, player_name: String, password: String = "") -> void:
	_send({"type": "join_game", "protocol": ShipTypes.PROTOCOL_VERSION,
		"game_code": game_code.to_upper(), "player_name": player_name, "password": password})


func send_reconnect(token: String) -> void:
	_send({"type": "reconnect", "protocol": ShipTypes.PROTOCOL_VERSION, "token": token})


func send_set_production(system_id: int, mode: int) -> void:
	_send({"type": "set_production", "system_id": system_id, "mode": mode})


func send_fleet(source: int, target: int, fighters: int, bombers: int, raid: bool = false,
		carriers: int = 0, escort: int = 0) -> void:
	_send({"type": "send_fleet", "source": source, "target": target, "fighters": fighters,
		"bombers": bombers, "raid": raid, "carriers": carriers, "escort": escort})


func send_patrol(source: int, waypoint: Vector2, fighters: int, bombers: int, cyclic: bool) -> void:
	_send({"type": "patrol", "source": source,
		"waypoint_x": waypoint.x, "waypoint_y": waypoint.y,
		"fighters": fighters, "bombers": bombers, "cyclic": cyclic})


func send_intercept(source: int, point: Vector2, fighters: int, bombers: int) -> void:
	_send({"type": "intercept", "source": source,
		"point_x": point.x, "point_y": point.y,
		"fighters": fighters, "bombers": bombers})


## FUT-22: push the full standing-orders list for this player (idempotent replace on the server).
func send_standing_orders(orders: Array) -> void:
	_send({"type": "set_standing_orders", "orders": orders})


# FUT-38 carrier orders (MP). Parked carriers are addressed by their hold-point waypoint (wx, wy).
func send_park_carrier(source: int, point: Vector2, fighters: int, bombers: int, carriers: int) -> void:
	_send({"type": "park_carrier", "source": source, "wx": point.x, "wy": point.y,
		"fighters": fighters, "bombers": bombers, "carriers": carriers})

func send_reload_carrier(source: int, point: Vector2, fighters: int) -> void:
	_send({"type": "reload_carrier", "source": source, "wx": point.x, "wy": point.y, "fighters": fighters})

func send_carrier_dispatch(point: Vector2, target: int, mode: int) -> void:
	# mode 0 = send whole carrier to target system; mode 1 = launch cargo fighters only
	_send({"type": "carrier_dispatch", "wx": point.x, "wy": point.y, "target": target, "mode": mode})

func send_carrier_repark(point: Vector2, new_point: Vector2) -> void:
	_send({"type": "carrier_repark", "wx": point.x, "wy": point.y, "nwx": new_point.x, "nwy": new_point.y})


func send_activate_shield(system_a: int, system_b: int) -> void:
	_send({"type": "activate_shield", "system_a": system_a, "system_b": system_b})


func send_build_station(position: Vector2) -> void:
	_send({"type": "build_station", "x": position.x, "y": position.y})


func send_build_station_battery(station_id: int) -> void:
	_send({"type": "build_station_battery", "station_id": station_id})


func send_build_station_carrier(station_id: int) -> void:
	_send({"type": "build_station_carrier", "station_id": station_id})


func send_end_turn() -> void:
	_send({"type": "end_turn"})


func send_retract_turn() -> void:
	_send({"type": "retract_turn"})


func send_reports_acked() -> void:
	_send({"type": "reports_acked"})


func send_list_games() -> void:
	_send({"type": "list_games", "protocol": ShipTypes.PROTOCOL_VERSION})


func send_start_game() -> void:
	_send({"type": "start_game"})


func send_load_game(game_code: String) -> void:
	_send({"type": "load_game", "protocol": ShipTypes.PROTOCOL_VERSION, "game_code": game_code.to_upper()})


func send_chat(text: String, recipient_id: int = -1, anonymous: bool = false) -> void:
	_send({"type": "chat_send", "text": text, "recipient_id": recipient_id, "anonymous": anonymous})


# ── Alliance / Diplomacy (FUT-29) ───────────────────────────────────────────────

func send_alliance_negotiate(partner_id: int, notice_rounds: int,
		my_fighters: int, my_bombers: int,
		partner_fighters: int, partner_bombers: int) -> void:
	_send({
		"type": "alliance_negotiate",
		"target_id": partner_id,
		"terms": {
			"notice_rounds": notice_rounds,
			"pay_a_fighters": my_fighters, "pay_a_bombers": my_bombers,
			"pay_b_fighters": partner_fighters, "pay_b_bombers": partner_bombers,
		}
	})


func send_alliance_set_logistics(neg_id: String, sources: Array, target: int) -> void:
	_send({"type": "alliance_set_logistics", "negotiation_id": neg_id,
		"sources": sources, "target": target})


func send_alliance_approve(neg_id: String) -> void:
	_send({"type": "alliance_approve", "negotiation_id": neg_id})


func send_alliance_cancel(neg_id: String) -> void:
	_send({"type": "alliance_cancel_negotiation", "negotiation_id": neg_id})


func send_alliance_terminate(alliance_id: String) -> void:
	_send({"type": "alliance_terminate", "alliance_id": alliance_id})


## FUT-49 Stufe 3′f/3′g — the bloc's collective acts. One message for both, because they have the same
## shape: kind "expel" (target = the member) or "notice" (value = the new common period).
func send_bloc_motion(kind: String, target: int, value: int) -> void:
	_send({"type": "bloc_motion", "kind": kind, "target": target, "value": value})


func send_bloc_motion_vote(motion_id: String, agree: bool) -> void:
	_send({"type": "bloc_motion_vote", "motion_id": motion_id, "agree": agree})


# ── Message dispatch ───────────────────────────────────────────────────────────

func _dispatch(data: Dictionary) -> void:
	message_received.emit(data)
	var msg_type: String = data.get("type", "")
	match msg_type:
		"game_joined":
			if DEBUG_NET:
				print("[Net] game_joined as player_id=%d, code=%s" % [data.get("player_id", -1), data.get("game_code", "")])
			_session_token = data.get("token", "")
			game_joined.emit(data.get("player_id", -1), _session_token, data.get("game_code", ""))
		"game_loaded":
			if DEBUG_NET:
				print("[Net] game_loaded code=%s" % data.get("game_code", ""))
			game_loaded.emit(data.get("game_code", ""))
		"lobby_state":
			# LM-87: whether the SERVER can reach a model. Absent on an older server → false, which is
			# the honest reading: unknown is not "yes".
			lobby_state_updated.emit(data.get("slots", []), data.get("game_code", ""),
				bool(data.get("llm_available", false)))
		"game_started":
			if DEBUG_NET:
				print("[Net] game_started received (has embedded state: %s)" % (not data.get("state", {}).is_empty()))
			game_started.emit()
			# Initial game state is embedded in game_started to guarantee atomic delivery
			var initial_state: Dictionary = data.get("state", {})
			if not initial_state.is_empty():
				game_state_updated.emit(initial_state)
		"game_state_update":
			if DEBUG_NET:
				print("[Net] game_state_update received")
			game_state_updated.emit(data.get("state", {}))
		"turn_resolved":
			if DEBUG_NET:
				print("[Net] turn_resolved received")
			# Server sends state + combat reports together after turn resolution
			var state = data.get("state", {})
			if not state.is_empty():
				game_state_updated.emit(state)
			var reports = data.get("combat_reports", [])
			if not reports.is_empty():
				combat_reports_received.emit(reports)
			# Eliminated with no reports: signal immediately so the UI can react.
			# With reports: main.gd checks is_eliminated after the last report is dismissed.
			if data.get("eliminated", false) and reports.is_empty():
				player_self_eliminated.emit()
		"combat_reports":
			combat_reports_received.emit(data.get("reports", []))
		"waiting_for_players":
			waiting_for_players.emit(
				data.get("ready", []),
				data.get("missing", []),
				data.get("slow_mode", false),
				float(data.get("deadline_unix", 0.0))
			)
		"player_disconnected":
			player_disconnected.emit(int(data.get("player_id", -1)), float(data.get("reconnect_timeout", 0.0)))
		"player_reconnected":
			player_reconnected.emit(int(data.get("player_id", -1)))
		"player_ai_takeover":
			player_ai_takeover.emit(int(data.get("player_id", -1)))
		"game_over":
			if DEBUG_NET:
				print("[Net] game_over winner_id=%d" % data.get("winner_id", -1))
			game_over.emit(int(data.get("winner_id", -1)), int(data.get("co_winner", -1)))
		"game_list":
			game_list_received.emit(data.get("games", []))
		"lobby_closed":
			lobby_closed.emit(data.get("reason", ""))
		"order_rejected":
			# #57: the server refused an order it had already been sent. Nothing handled this before,
			# so both a validation failure and a post-submit order vanished without a trace.
			if DEBUG_NET:
				print("[Net] order rejected: %s" % data.get("reason", ""))
			order_rejected.emit(str(data.get("reason", "")), data.get("order", {}))
		"error":
			if DEBUG_NET:
				print("[Net] server error: %s" % data.get("message", ""))
			server_error.emit(data.get("message", "unknown error"))
		"chat_message":
			chat_message_received.emit(data)
		"chat_history":
			chat_history_received.emit(data.get("messages", []))
		"alliance_event":
			alliance_event_received.emit(data)
		"ping":
			# Heartbeat: reply immediately so the server can tell this connection is still alive even
			# through a silent network drop it would otherwise never detect (STATE_CLOSED only fires on
			# a clean close or a TCP reset, which a backgrounded/killed browser tab may never send).
			_send({"type": "pong"})


# ── Internal ───────────────────────────────────────────────────────────────────

func _send(data: Dictionary) -> void:
	if not _connected:
		push_warning("NetworkClient: tried to send while not connected")
		return
	var json = JSON.stringify(data)
	if DEBUG_NET:
		print("[Net] >> %s" % json.left(200))
	_peer.send_text(json)
