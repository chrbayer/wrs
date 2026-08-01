class_name NetworkGameBackend
extends GameBackend

## FUT-22 – Multiplayer backend: routes all game actions through NetworkClient to the server.
##
## The UI calls the same GameBackend interface as in single-player.
## This class translates those calls into WebSocket messages and caches the last
## received game state snapshot so the UI can read it synchronously.

var _client: NetworkClient = null
var _player_id: int = -1
var _last_state: Dictionary = {}
var _last_combat_reports: Array = []
## Game code of the active session — set by the lobby after creating the backend.
var game_code: String = ""


func _init(client: NetworkClient, player_id: int) -> void:
	_client = client
	_player_id = player_id
	_client.game_state_updated.connect(_on_state_updated)
	_client.combat_reports_received.connect(_on_combat_reports)
	_client.waiting_for_players.connect(_on_waiting_for_players)
	_client.game_over.connect(_on_game_over)
	_client.player_disconnected.connect(func(pid, timeout): player_disconnected.emit(pid, timeout))
	_client.player_reconnected.connect(func(pid): player_reconnected.emit(pid))
	_client.player_ai_takeover.connect(func(pid): player_ai_takeover.emit(pid))
	_client.player_self_eliminated.connect(func(): player_self_eliminated.emit())
	_client.chat_message_received.connect(func(msg): chat_message_received.emit(msg))
	_client.chat_history_received.connect(func(msgs): chat_history_received.emit(msgs))
	_client.alliance_event_received.connect(func(d): alliance_event.emit(d))
	_client.order_rejected.connect(func(reason, order): order_rejected.emit(reason, order))  # #57


# ── GameBackend overrides ──────────────────────────────────────────────────────

func start() -> void:
	pass  # Connection already established before this backend is created


func stop() -> void:
	if _client:
		_client.disconnect_from_server()
		_client.queue_free()
		_client = null


func set_production(system_id: int, mode: int) -> void:
	_client.send_set_production(system_id, mode)


func send_fleet(source: int, target: int, fighters: int, bombers: int, raid: bool = false,
		carriers: int = 0, escort: int = 0) -> void:
	_client.send_fleet(source, target, fighters, bombers, raid, carriers, escort)


func send_patrol(source: int, waypoint: Vector2, fighters: int, bombers: int, cyclic: bool) -> void:
	_client.send_patrol(source, waypoint, fighters, bombers, cyclic)


func send_intercept(source: int, point: Vector2, fighters: int, bombers: int) -> void:
	_client.send_intercept(source, point, fighters, bombers)


func set_standing_orders(orders: Array) -> void:
	_client.send_standing_orders(orders)


func park_carrier(source: int, point: Vector2, fighters: int, bombers: int, carriers: int) -> void:
	_client.send_park_carrier(source, point, fighters, bombers, carriers)

func reload_carrier(source: int, point: Vector2, fighters: int) -> void:
	_client.send_reload_carrier(source, point, fighters)

func carrier_dispatch(point: Vector2, target: int, mode: int) -> void:
	_client.send_carrier_dispatch(point, target, mode)

func carrier_repark(point: Vector2, new_point: Vector2) -> void:
	_client.send_carrier_repark(point, new_point)


func activate_shield(system_a: int, system_b: int) -> void:
	_client.send_activate_shield(system_a, system_b)


func build_station(position: Vector2) -> void:
	_client.send_build_station(position)


func build_station_battery(station_id: int) -> void:
	_client.send_build_station_battery(station_id)


func build_station_carrier(station_id: int) -> void:
	_client.send_build_station_carrier(station_id)


func end_turn() -> void:
	_client.send_end_turn()


func retract_turn() -> void:
	_client.send_retract_turn()


func reports_acked() -> void:
	_client.send_reports_acked()


func get_game_state() -> Dictionary:
	return _last_state


func get_local_player_id() -> int:
	return _player_id


# ── Internal signal handlers ───────────────────────────────────────────────────

func _on_state_updated(state: Dictionary) -> void:
	_last_state = state
	state_updated.emit()


func _on_combat_reports(reports: Array) -> void:
	_last_combat_reports = reports
	combat_reports_ready.emit(reports)


func _on_waiting_for_players(ready: Array, missing: Array, slow_mode: bool, deadline_unix: float) -> void:
	waiting_for_players.emit(ready, missing, slow_mode, deadline_unix)


func _on_game_over(winner_id: int, ally_id: int = -1) -> void:
	game_over.emit(winner_id, ally_id)  # FUT-44


func send_chat(text: String, recipient_id: int = -1, anonymous: bool = false) -> void:
	_client.send_chat(text, recipient_id, anonymous)


# ── Alliance / Diplomacy (FUT-29) ───────────────────────────────────────────────

func alliance_negotiate(partner_id: int, notice_rounds: int,
		my_fighters: int, my_bombers: int,
		partner_fighters: int, partner_bombers: int) -> void:
	_client.send_alliance_negotiate(partner_id, notice_rounds,
		my_fighters, my_bombers, partner_fighters, partner_bombers)


func alliance_set_logistics(neg_id: String, sources: Array, target: int) -> void:
	_client.send_alliance_set_logistics(neg_id, sources, target)


func alliance_approve(neg_id: String) -> void:
	_client.send_alliance_approve(neg_id)


func alliance_cancel(neg_id: String) -> void:
	_client.send_alliance_cancel(neg_id)


func alliance_terminate(alliance_id: String) -> void:
	_client.send_alliance_terminate(alliance_id)
func bloc_motion(kind: String, target: int, value: int) -> void:
	_client.send_bloc_motion(kind, target, value)


func bloc_motion_vote(motion_id: String, agree: bool) -> void:
	_client.send_bloc_motion_vote(motion_id, agree)


## Pre-populate the initial game state when reconnecting mid-game.
## Called by the lobby before game_ready is emitted, so main.gd can read the
## state synchronously via get_game_state() in _start_multiplayer_game().
func load_initial_state(state: Dictionary) -> void:
	_last_state = state


## Returns the last received combat reports and clears the buffer.
func pop_combat_reports() -> Array:
	var reports = _last_combat_reports.duplicate()
	_last_combat_reports.clear()
	return reports
