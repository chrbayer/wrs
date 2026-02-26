class_name GameStateSerializer
extends RefCounted

## Serializes and deserializes the complete game state for network transport (FUT-22).
##
## All Vector2 values become {"x": float, "y": float} dicts.
## All enums become ints.
## Station "node" (Area2D) is excluded — it is a scene-tree object.
## system_memory uses string keys because JSON only supports string keys.


## Serialize the full game state from main.gd into a JSON-compatible Dictionary.
## game: the main.gd Node (or any object with the expected game-state vars)
static func serialize(game: Node) -> Dictionary:
	return {
		"turn": game.current_turn,
		"current_player": game.current_player,
		"next_station_id": game.next_station_id,
		"players": _serialize_players(game.players),
		"systems": _serialize_systems(game.systems),
		"fleets": _serialize_fleets(game.fleets),
		"stations": _serialize_stations(game.stations),
		"shield_lines": game.shield_lines.duplicate(true),
		"shield_activations": game.shield_activations.duplicate(true),
		"standing_orders": _serialize_standing_orders(game.standing_orders),
		"system_memory": _serialize_system_memory(game.system_memory),
	}


## Serialize game state filtered for a specific player (Fog of War).
## For now this is a stub — it returns the full state.
## Full FoW filtering is implemented as part of FUT-22 server step 3.
static func serialize_for_player(game: Node, player_id: int) -> Dictionary:
	var state = serialize(game)
	state["for_player"] = player_id
	return state


## Apply a previously serialized state back onto game.
## Reconstructs players, systems (logic only), fleets, stations (logic only).
## Does NOT rebuild scene-tree nodes — call game._rebuild_visuals() (or equivalent) afterwards.
static func deserialize(data: Dictionary, game: Node) -> void:
	game.current_turn = data["turn"]
	game.current_player = data["current_player"]
	game.next_station_id = data["next_station_id"]

	# Players
	game.players.clear()
	for pd in data["players"]:
		game.players.append(Player.from_dict(pd))

	# Systems — update existing nodes by system_id (nodes must already exist in tree)
	var systems_by_id: Dictionary = {}
	for sys in game.systems:
		systems_by_id[sys.system_id] = sys
	for sd in data["systems"]:
		var sid: int = sd["system_id"]
		if systems_by_id.has(sid):
			systems_by_id[sid].apply_dict(sd)

	# Fleets
	game.fleets.clear()
	for fd in data["fleets"]:
		game.fleets.append(Fleet.from_dict(fd))

	# Stations (logic fields only — "node" field preserved from existing list)
	var existing_nodes: Dictionary = {}
	for st in game.stations:
		existing_nodes[st["id"]] = st.get("node", null)
	game.stations.clear()
	for sd in data["stations"]:
		var st = _station_from_dict(sd)
		if existing_nodes.has(st["id"]):
			st["node"] = existing_nodes[st["id"]]
		game.stations.append(st)

	# Shield lines & activations
	game.shield_lines = data["shield_lines"].duplicate(true)
	game.shield_activations = data["shield_activations"].duplicate(true)

	# Standing orders
	game.standing_orders = _deserialize_standing_orders(data["standing_orders"])

	# System memory
	game.system_memory = _deserialize_system_memory(data["system_memory"])


# ── Players ────────────────────────────────────────────────────────────────────

static func _serialize_players(players: Array) -> Array:
	var out: Array = []
	for p in players:
		out.append(p.to_dict())
	return out


# ── Systems ────────────────────────────────────────────────────────────────────

static func _serialize_systems(systems: Array) -> Array:
	var out: Array = []
	for sys in systems:
		out.append(sys.to_dict())
	return out


# ── Fleets ─────────────────────────────────────────────────────────────────────

static func _serialize_fleets(fleets: Array) -> Array:
	var out: Array = []
	for f in fleets:
		out.append(f.to_dict())
	return out


# ── Stations ───────────────────────────────────────────────────────────────────

static func _serialize_stations(stations: Array) -> Array:
	var out: Array = []
	for st in stations:
		out.append(_station_to_dict(st))
	return out


static func _station_to_dict(st: Dictionary) -> Dictionary:
	return {
		"id": st["id"],
		"name": st["name"],
		"position_x": st["position"].x,
		"position_y": st["position"].y,
		"owner_id": st["owner_id"],
		"operative": st["operative"],
		"build_progress": st["build_progress"],
		"material": st["material"],
		"fighter_count": st["fighter_count"],
		"bomber_count": st["bomber_count"],
		"battery_count": st["battery_count"],
		"building_battery": st["building_battery"],
		"battery_build_progress": st["battery_build_progress"],
		"battery_material": st["battery_material"],
		"discovered_by": st["discovered_by"].duplicate(),
		"shield_activating": st.get("shield_activating", false),
		"shield_activate_progress": st.get("shield_activate_progress", 0),
	}


static func _station_from_dict(d: Dictionary) -> Dictionary:
	return {
		"id": d["id"],
		"name": d["name"],
		"position": Vector2(d["position_x"], d["position_y"]),
		"owner_id": d["owner_id"],
		"operative": d["operative"],
		"build_progress": d["build_progress"],
		"material": d["material"],
		"fighter_count": d["fighter_count"],
		"bomber_count": d["bomber_count"],
		"battery_count": d["battery_count"],
		"building_battery": d["building_battery"],
		"battery_build_progress": d["battery_build_progress"],
		"battery_material": d["battery_material"],
		"discovered_by": (d["discovered_by"] as Array).duplicate(),
		"shield_activating": d.get("shield_activating", false),
		"shield_activate_progress": d.get("shield_activate_progress", 0),
		"node": null,  # Reconstructed separately by game code
	}


# ── Standing Orders ────────────────────────────────────────────────────────────
# Key type: int player_id → must be stringified for JSON

static func _serialize_standing_orders(standing_orders: Dictionary) -> Dictionary:
	var out: Dictionary = {}
	for pid in standing_orders:
		out[str(pid)] = standing_orders[pid].duplicate(true)
	return out


static func _deserialize_standing_orders(d: Dictionary) -> Dictionary:
	var out: Dictionary = {}
	for key in d:
		out[int(key)] = (d[key] as Array).duplicate(true)
	return out


# ── System Memory ──────────────────────────────────────────────────────────────
# Structure: { player_id (int) : { system_id (int) : { memory dict } } }
# Both int keys must be stringified for JSON.

static func _serialize_system_memory(system_memory: Dictionary) -> Dictionary:
	var out: Dictionary = {}
	for pid in system_memory:
		var inner: Dictionary = {}
		for sid in system_memory[pid]:
			inner[str(sid)] = system_memory[pid][sid].duplicate(true)
		out[str(pid)] = inner
	return out


static func _deserialize_system_memory(d: Dictionary) -> Dictionary:
	var out: Dictionary = {}
	for pkey in d:
		var inner: Dictionary = {}
		for skey in d[pkey]:
			inner[int(skey)] = (d[pkey][skey] as Dictionary).duplicate(true)
		out[int(pkey)] = inner
	return out
