class_name GameBackend
extends RefCounted

## FUT-22 – Abstract backend interface (IGameBackend).
##
## The UI (main.gd) calls these methods instead of directly manipulating game
## state. Single-player uses LocalGameBackend; multiplayer uses NetworkGameBackend.
##
## All methods that need asynchronous results should emit signals defined here
## or in subclasses.

signal state_updated()
signal combat_reports_ready(reports: Array)
signal game_over(winner_id: int, ally_id: int)  # FUT-44: ally_id = shared-victory partner or -1
signal waiting_for_players(ready: Array, missing: Array, slow_mode: bool, deadline_unix: float)
signal player_disconnected(player_id: int, reconnect_timeout: float)
signal player_reconnected(player_id: int)
signal player_ai_takeover(player_id: int)
signal player_self_eliminated()
signal chat_message_received(msg: Dictionary)
signal chat_history_received(messages: Array)
signal alliance_event(data: Dictionary)
signal order_rejected(reason: String, order: Dictionary)  # #57 (network backend only)


# ── Game lifecycle ─────────────────────────────────────────────────────────────

## Called once after setup; subclasses initialize their specific state here.
func start() -> void:
	pass


## Called to cleanly shut down (disconnect, free resources).
func stop() -> void:
	pass


# ── Player orders ──────────────────────────────────────────────────────────────

func set_production(system_id: int, mode: int) -> void:
	pass


func send_fleet(source: int, target: int, fighters: int, bombers: int, raid: bool = false,
		carriers: int = 0, escort: int = 0) -> void:
	pass


func activate_shield(system_a: int, system_b: int) -> void:
	pass


func build_station(position: Vector2) -> void:
	pass


func build_station_battery(station_id: int) -> void:
	pass


func build_station_carrier(station_id: int) -> void:
	pass


func end_turn() -> void:
	pass


## FUT-28: Retract a previously submitted turn in slow mode.
func retract_turn() -> void:
	pass

func reports_acked() -> void: pass


# ── State access ───────────────────────────────────────────────────────────────

## Returns a Dictionary with the full game state visible to the local player.
## In single-player this is the live game object; in multiplayer it's the last
## server-sent snapshot.
func get_game_state() -> Dictionary:
	return {}


## Returns the player_id of the local human player.
func get_local_player_id() -> int:
	return 0


# ── Alliance / Diplomacy (FUT-29) ───────────────────────────────────────────────

## `terms` is what AllianceRules.make_terms() produces, stated from the PROPOSER's side (FUT-49
## Stufe 4). One dictionary rather than seven positional ints, and the same shape the MP wire has
## carried since AL-30.
func alliance_negotiate(partner_id: int, terms: Dictionary) -> void:
	pass


func alliance_set_logistics(neg_id: String, sources: Array, target: int) -> void:
	pass


func alliance_approve(neg_id: String) -> void:
	pass


func alliance_cancel(neg_id: String) -> void:
	pass


func alliance_terminate(alliance_id: String) -> void:
	pass
