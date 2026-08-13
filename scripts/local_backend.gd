class_name LocalGameBackend
extends GameBackend

## FUT-22 – Single-player backend (wraps the existing main.gd game node).
##
## The game node runs the full local simulation just as before.
## This class is a thin shim so the UI can talk through IGameBackend without
## knowing whether it is connected to a server or running locally.

var _game: Node = null


func _init(game_node: Node) -> void:
	_game = game_node


# ── GameBackend overrides ──────────────────────────────────────────────────────

func start() -> void:
	# Game is already started when main.gd calls _new_game(); nothing extra needed.
	pass


func stop() -> void:
	_game = null


func set_production(system_id: int, mode: int) -> void:
	if _game == null:
		return
	var system = _find_system(system_id)
	if system:
		system.set_production_mode(mode as StarSystem.ProductionMode)


func send_fleet(source: int, target: int, fighters: int, bombers: int, raid: bool = false,
		carriers: int = 0, escort: int = 0) -> void:
	if _game == null:
		return
	# Delegate to main.gd's existing send logic. The raid flag is unused via this programmatic
	# path in v1 (AI / standing orders do not raid); FUT-42 raids are a human UI action. Carriers
	# are a human UI action too (built/sent directly in main.gd), so carriers/escort are unused here.
	if _game.has_method("_send_fleet_from_system"):
		_game._send_fleet_from_system(source, target, fighters, bombers)


func end_turn() -> void:
	if _game == null:
		return
	if _game.has_method("_end_turn"):
		_game._end_turn()


func get_game_state() -> Dictionary:
	if _game == null:
		return {}
	return GameStateSerializer.serialize(_game)


func get_local_player_id() -> int:
	if _game == null:
		return 0
	return _game.current_player


# ── Alliance / Diplomacy (FUT-29) ───────────────────────────────────────────────

func alliance_negotiate(partner_id: int, notice_rounds: int,
		my_fighters: int, my_bombers: int,
		partner_fighters: int, partner_bombers: int) -> void:
	if _game == null:
		return
	_game._hotseat_alliance_negotiate(partner_id, notice_rounds,
		my_fighters, my_bombers, partner_fighters, partner_bombers)


func alliance_set_logistics(neg_id: String, sources: Array, target: int) -> void:
	if _game == null:
		return
	_game._hotseat_alliance_set_logistics(neg_id, sources, target)


func alliance_approve(neg_id: String) -> void:
	if _game == null:
		return
	_game._hotseat_alliance_approve(neg_id)


func alliance_cancel(neg_id: String) -> void:
	if _game == null:
		return
	_game._hotseat_alliance_cancel(neg_id, "human")


func alliance_terminate(alliance_id: String) -> void:
	if _game == null:
		return
	_game._hotseat_alliance_terminate(alliance_id, "human")


# ── Helpers ────────────────────────────────────────────────────────────────────

func _find_system(system_id: int) -> StarSystem:
	if _game == null:
		return null
	for sys in _game.systems:
		if sys.system_id == system_id:
			return sys
	return null
