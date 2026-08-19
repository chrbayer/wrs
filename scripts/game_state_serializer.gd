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
		"seed": game._game_seed,
		"current_player": game.current_player,
		"next_station_id": game.next_station_id,
		"next_marauder_turn": game._next_marauder_turn,
		"marauder_held_systems": game._marauder_held_systems.duplicate(true),
		"contested_system_ids": game._contested_system_ids.duplicate(),
		"next_contested_rotation_turn": game._next_contested_rotation_turn,
		"contested_pending_remove": game._contested_pending_remove,
		"contested_pending_add": game._contested_pending_add,
		"contested_double_prod": game._contested_double_prod.duplicate(true),
		"contested_pvp_happened": game._contested_pvp_happened.duplicate(true),
		"ruleset": game.game_ruleset.to_dict() if game.game_ruleset != null else {},  # FUT-45 MP: sync active modules to clients
		"players": _serialize_players(game.players),
		"systems": _serialize_systems(game.systems),
		"fleets": _serialize_fleets(game.fleets_in_transit),
		"stations": _serialize_stations(game.stations),
		"shield_lines": game.shield_lines.duplicate(true),
		"shield_activations": game.shield_activations.duplicate(true),
		"standing_orders": _serialize_standing_orders(game.standing_orders),
		"system_memory": _serialize_system_memory(game.system_memory),
		# FUT-48: per-player statistics history. Additive optional key — an older save simply has
		# none and starts its curve from the load point, so no SAVE_VERSION bump is needed.
		"stats_history": _serialize_stats_history(game._stats_history),
		"stats_combat": _serialize_stats_combat(game._stats_combat),
		"stats_combat_foes": _serialize_stats_foes(game._stats_combat_foes),
		"stats_territory": _serialize_stats_territory(game._stats_territory),
		"fleet_blip_memory": _serialize_fleet_blip_memory(game._fleet_blip_memory),
		# ToDo #182: die noch nicht gelesenen Kampfmeldungen der VORrunde. Sie sind rundenfluechtig
		# und standen darum nie im Spielstand — aber die KI entscheidet aus ihnen (Gegenangriff,
		# Verteidigungsmodus). Ohne sie ist ein Schnappschuss NICHT selbsttragend: der Replay einer
		# Runde nach einem Kampf erzeugte andere Zuege als die Originalpartie, und zwar still.
		# Additiver Schluessel wie `stats_history` — ein aelterer Spielstand hat ihn schlicht nicht.
		"pending_combat_reports": _serialize_pending_reports(game.pending_combat_reports),
	}


## FUT-48 stage 3: the full board for a player who may legitimately see it (eliminated, or the game
## is over). Deliberately NOT plain serialize(): "the fog lifts" means the MAP, not everything the
## server happens to hold. Three things stay private even here, because they are not board state and
## an eliminated player can still talk to a living one:
##   * standing orders  — other players' future intentions
##   * ai_tactic        — masked exactly as the fog-of-war path masks it
##   * system_memory    — each player's own slice only; the client applies this wholesale
## The client-local statistics series are dropped too: the server's copies belong to its own game
## instance, and sending them would overwrite what the client has recorded for itself.
static func serialize_reveal_for_player(game: Node, player_id: int) -> Dictionary:
	var s := serialize(game)
	s["fow_enabled"] = false
	s["full_reveal"] = true
	var players_out: Array = []
	for p in game.players:
		var pd = p.to_dict()
		if p.id != player_id:
			pd["ai_tactic"] = int(Player.AiTactic.NONE)
		players_out.append(pd)
	s["players"] = players_out
	var standing_out: Dictionary = {}
	if game.standing_orders.has(player_id):
		standing_out[str(player_id)] = game.standing_orders[player_id].duplicate(true)
	s["standing_orders"] = standing_out
	var memory_out: Dictionary = {}
	var own_memory: Dictionary = game.system_memory.get(player_id, {})
	if not own_memory.is_empty():
		var inner: Dictionary = {}
		for sid in own_memory:
			inner[str(sid)] = own_memory[sid].duplicate(true)
		memory_out[str(player_id)] = inner
	s["system_memory"] = memory_out
	s.erase("stats_history")
	s.erase("stats_combat")
	s.erase("stats_combat_foes")
	s.erase("stats_territory")
	s.erase("pending_combat_reports")  # ToDo #182: KI-Eingabe, kein Brettzustand
	return s


## Serialize game state filtered for a specific player (Fog of War).
## Each player only receives data about systems/fleets/stations within their scan range
## or previously seen (system_memory). This prevents network-inspection cheating.
## When fow_enabled = false the full unfiltered state is returned (all players see everything).
static func serialize_for_player(game: Node, player_id: int, fow_enabled: bool = true) -> Dictionary:
	if not fow_enabled:
		var s := serialize(game)
		s["fow_enabled"] = false
		# ToDo #182: KI-Eingabe, kein Brettzustand — und was hier drin steht, geht ueber die Leitung.
		# Draussen lassen heisst: der Schnappschuss-Schluessel ist KEINE Protokollaenderung.
		s.erase("pending_combat_reports")
		return s
	# FUT-48 SC-08 / stage 3: the fog lifts once the game is over, and for a player who is already
	# out — they cannot act on it any more, and the review is the point of the statistics screen for
	# them. This is a deliberate exception inside the function whose whole job is to filter, so it is
	# narrow by construction: `is_eliminated` and `game_ended` are the only two doors, and what goes
	# through is built by serialize_reveal_for_player(), NOT by handing over serialize() wholesale.
	if game.game_ended:
		return serialize_reveal_for_player(game, player_id)
	if player_id >= 0 and player_id < game.players.size() and game.players[player_id].is_eliminated:
		return serialize_reveal_for_player(game, player_id)
	# Phase 3 — Shared vision: collect allied player IDs.
	# AL-23a/AL-23b (#60): an alliance under notice still binds, so it still shares vision — but NOT
	# for the side that gave the notice. They chose the moment; letting them keep sight through the
	# notice period would hand the party walking out a free reconnaissance window against a partner
	# who by then knows an attack is coming.
	var allied_ids: Dictionary = {}  # player_id -> true (for O(1) lookup)
	for al in game.alliances:
		var st: String = str(al.get("status", ""))
		if st != "active" and st != "terminating":
			continue
		if st == "terminating" and int(al.get("terminated_by", -1)) == player_id:
			continue
		if al.get("player_a") == player_id:
			allied_ids[al["player_b"]] = true
		elif al.get("player_b") == player_id:
			allied_ids[al["player_a"]] = true

	# Build point scan sources (owned stars + stations). #53: an ally's scan sources count too — shared
	# vision should extend to whatever the ally can see, not just the ally's own systems (which are
	# already unconditionally visible below via allied_ids on visible_ids).
	var scan_sources: Array = []
	for sys in game.systems:
		if sys.owner_id == player_id or allied_ids.has(sys.owner_id):
			scan_sources.append({"pos": sys.position, "radius": UniverseGenerator.MAX_SYSTEM_DISTANCE})
	for station in game.stations:
		if (station["owner_id"] == player_id or allied_ids.has(station["owner_id"])) and station["operative"]:
			scan_sources.append({"pos": station["position"], "radius": UniverseGenerator.MAX_SYSTEM_DISTANCE})
	# Patrol fleets scan the already-traveled portion of their path.
	var patrol_corridors: Array = []
	for f in game.fleets_in_transit:
		if f.is_patrol and (f.owner_id == player_id or allied_ids.has(f.owner_id)):
			var home_id: int = f.source_system_id if f.outbound else f.target_system_id
			var home_pos: Vector2 = game._get_entity_position(home_id)
			if home_pos == Vector2.ZERO:
				continue
			var total: int = f.fighter_count + f.bomber_count
			var r := minf(ShipTypes.SENSOR_MAX_RADIUS,
						  ShipTypes.SENSOR_BASE_PATROL + total * ShipTypes.SENSOR_PER_SHIP_PATROL)
			var tt := float(f.arrival_turn - f.departure_turn)
			var pp := clampf(float(game.current_turn - 1 - f.departure_turn) / tt, 0.0, 1.0) if tt > 0.0 else 0.0
			var pc := clampf(float(game.current_turn - f.departure_turn) / tt, 0.0, 1.0) if tt > 0.0 else 1.0
			var seg_s: Vector2
			var seg_e: Vector2
			if f.outbound:
				seg_s = home_pos.lerp(f.waypoint, pp)
				seg_e = home_pos.lerp(f.waypoint, pc)
			else:
				seg_s = f.waypoint.lerp(home_pos, pp)
				seg_e = f.waypoint.lerp(home_pos, pc)
			patrol_corridors.append({"start": seg_s, "end": seg_e, "radius": r})

	# Determine which systems are currently visible
	var visible_ids: Dictionary = {}  # system_id -> true
	for sys in game.systems:
		if sys.owner_id == player_id or allied_ids.has(sys.owner_id):
			# Own and allied systems always visible (Phase 3)
			visible_ids[sys.system_id] = true
			continue
		for src in scan_sources:
			if sys.position.distance_to(src["pos"]) <= src["radius"]:
				visible_ids[sys.system_id] = true
				break
		if not visible_ids.has(sys.system_id):
			for corridor in patrol_corridors:
				if game._point_to_segment_distance(sys.position, corridor["start"], corridor["end"]) <= corridor["radius"]:
					visible_ids[sys.system_id] = true
					break

	# Collect system memory for this player
	var player_memory: Dictionary = game.system_memory.get(player_id, {})

	# Build filtered systems list
	var systems_out: Array = []
	for sys in game.systems:
		var sd = sys.to_dict()
		if visible_ids.has(sys.system_id):
			if sys.owner_id != player_id and not allied_ids.has(sys.owner_id):
				# Visible but not owned and not allied: apply FoW info from memory
				var mem = player_memory.get(sys.system_id, {})
				sd["fighter_count"] = mem.get("fighter_count", "?")
				sd["bomber_count"] = mem.get("bomber_count", 0)
				sd["battery_count"] = mem.get("battery_count", -1)
				sd["fow_visible"] = true
			# Owned or allied: full data included as-is (Phase 3)
			systems_out.append(sd)
		elif player_memory.has(sys.system_id):
			# Not currently visible but remembered
			var mem = player_memory[sys.system_id]
			sd["owner_id"] = mem.get("owner_id", sys.owner_id)
			sd["fighter_count"] = mem.get("fighter_count", "?")
			sd["bomber_count"] = mem.get("bomber_count", 0)
			sd["battery_count"] = mem.get("battery_count", -1)
			sd["fow_remembered"] = true
			systems_out.append(sd)
		# Completely unknown systems are not sent at all

	# Known system ids for shield line filtering (visible + remembered)
	var known_ids: Dictionary = visible_ids.duplicate()
	for sid in player_memory:
		known_ids[sid] = true

	# Fleets: own AND allied fleets always fully visible (#55 — matches AL-48a's "no range check" for
	# allied systems, extended to fleets in transit instead of leaving them at enemy-grade blip-only).
	# Enemy/marauder fleets only if source or target system is visible. Marauders have
	# source_system_id = -1 so they appear when the target system is in scan range.
	var fleets_out: Array = []
	for f in game.fleets_in_transit:
		if f.owner_id == player_id or allied_ids.has(f.owner_id):
			fleets_out.append(f.to_dict())
		elif visible_ids.has(f.target_system_id) or visible_ids.has(f.source_system_id):
			fleets_out.append(f.to_dict())

	# Stations: only if this player is in discovered_by
	var stations_out: Array = []
	for st in game.stations:
		if player_id in st["discovered_by"]:
			stations_out.append(_station_to_dict(st))

	# Shield lines: only if both endpoints are known
	var shield_lines_out: Array = []
	for line in game.shield_lines:
		if known_ids.has(line["system_a"]) and known_ids.has(line["system_b"]):
			shield_lines_out.append(line.duplicate())

	var shield_activations_out: Array = []
	for act in game.shield_activations:
		if known_ids.has(act["system_a"]) and known_ids.has(act["system_b"]):
			shield_activations_out.append(act.duplicate())

	# Standing orders: only this player's own orders
	var standing_orders_out: Dictionary = {}
	if game.standing_orders.has(player_id):
		standing_orders_out[str(player_id)] = game.standing_orders[player_id].duplicate(true)

	# System memory: only this player's slice
	var memory_out: Dictionary = {}
	var inner: Dictionary = {}
	for sid in player_memory:
		inner[str(sid)] = player_memory[sid].duplicate(true)
	if not inner.is_empty():
		memory_out[str(player_id)] = inner

	# Players: full data for self; name/eliminated only for others (no AI tactic leakage)
	var players_out: Array = []
	for p in game.players:
		var pd = p.to_dict()
		if p.id != player_id:
			pd["ai_tactic"] = int(Player.AiTactic.NONE)
		players_out.append(pd)

	# Fleet blip memory for this player (FUT-05 Phase 3)
	var blip_memory_out: Dictionary = _serialize_fleet_blip_memory(
		game._mp_blip_memory.get(player_id, {}))

	return {
		"turn": game.current_turn,
		"seed": game._game_seed,
		"current_player": game.current_player,
		"next_station_id": game.next_station_id,
		"next_marauder_turn": game._next_marauder_turn,
		"marauder_held_systems": game._marauder_held_systems.duplicate(true),
		"contested_system_ids": game._contested_system_ids.duplicate(),
		"next_contested_rotation_turn": game._next_contested_rotation_turn,
		"contested_pending_remove": game._contested_pending_remove,
		"contested_pending_add": game._contested_pending_add,
		"contested_double_prod": game._contested_double_prod.duplicate(true),
		"contested_pvp_happened": game._contested_pvp_happened.duplicate(true),
		"for_player": player_id,
		"fow_enabled": true,
		# RS-15: the active module set must ride along HERE too, not only in the unfiltered serialize().
		# This is the path every client takes whenever fog of war is on (the default), and a missing key
		# makes Ruleset.from_dict default to FULL — the client would then show entry points for modules
		# the host disabled. The ruleset is game-wide configuration agreed in the lobby, not per-player
		# information, so it is not a fog-of-war leak.
		"ruleset": game.game_ruleset.to_dict() if game.game_ruleset != null else {},
		"dominance": game._get_player_dominance(player_id),
		"players": players_out,
		"systems": systems_out,
		"fleets": fleets_out,
		"stations": stations_out,
		"shield_lines": shield_lines_out,
		"shield_activations": shield_activations_out,
		"standing_orders": standing_orders_out,
		"system_memory": memory_out,
		"fleet_blip_memory": blip_memory_out,
	}


## Public wrappers used by main.gd for multiplayer state application
static func station_from_dict(d: Dictionary) -> Dictionary:
	return _station_from_dict(d)

static func restore_system_memory(d: Dictionary) -> Dictionary:
	return _deserialize_system_memory(d)

static func restore_standing_orders(d: Dictionary) -> Dictionary:
	return _deserialize_standing_orders(d)

## Restore fleet blip memory, discarding entries older than min_turn.
static func restore_fleet_blip_memory(d: Dictionary, min_turn: int) -> Dictionary:
	return _deserialize_fleet_blip_memory(d, min_turn)


## Apply a previously serialized state back onto game.
## Reconstructs players, systems (logic only), fleets, stations (logic only).
## Does NOT rebuild scene-tree nodes — call game._rebuild_visuals() (or equivalent) afterwards.
static func deserialize(data: Dictionary, game: Node) -> void:
	game.current_turn = data["turn"]
	game._game_seed = int(data.get("seed", 0))  # FUT: carry the seed so the client can display it
	if game._seed_label:
		game._seed_label.text = game._t("seed_display") % game._game_seed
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
	game.fleets_in_transit.clear()
	for fd in data["fleets"]:
		game.fleets_in_transit.append(Fleet.from_dict(fd))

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
	game._stats_history = _deserialize_stats_history(data.get("stats_history", {}))
	game.pending_combat_reports = _deserialize_pending_reports(
		data.get("pending_combat_reports", {}))
	game._stats_combat = _deserialize_stats_combat(data.get("stats_combat", {}))
	game._stats_combat_foes = _deserialize_stats_foes(data.get("stats_combat_foes", {}))
	game._stats_territory = _deserialize_stats_territory(data.get("stats_territory", {}))

	# Fleet blip memory (FUT-05 Phase 2)
	var min_turn: int = int(data["turn"]) - 1
	game._fleet_blip_memory = _deserialize_fleet_blip_memory(data.get("fleet_blip_memory", {}), min_turn)

	# Contested systems (FUT-35)
	game._contested_system_ids.clear()
	for v in data.get("contested_system_ids", []):
		game._contested_system_ids.append(int(v))
	game._next_contested_rotation_turn = int(data.get("next_contested_rotation_turn", 0))
	game._contested_pending_remove = int(data.get("contested_pending_remove", -1))
	game._contested_pending_add = int(data.get("contested_pending_add", -1))
	game._contested_double_prod = data.get("contested_double_prod", {})
	game._contested_pvp_happened = data.get("contested_pvp_happened", {})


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
		"discovered_by": (d["discovered_by"] as Array).map(func(x): return int(x)),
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

## FUT-48 §4.4: {player_id: {losses_f, losses_b, kills_f, kills_b}}, string keys for JSON.
static func _serialize_stats_combat(tally: Dictionary) -> Dictionary:
	var out: Dictionary = {}
	for pid in tally:
		out[str(pid)] = (tally[pid] as Dictionary).duplicate()
	return out


static func _deserialize_stats_combat(d: Dictionary) -> Dictionary:
	var out: Dictionary = {}
	for pkey in d:
		var entry: Dictionary = {}
		for k in d[pkey]:
			entry[k] = int(d[pkey][k])   # JSON floats — these are counters
		out[int(pkey)] = entry
	return out


## FUT-48 SC-21: {player_id: {foe_id: {counters}}}. TWO levels of int keys, both stringified for
## JSON — and both cast back, because a float key does not match an int lookup even when `==` says
## the numbers are equal (the hazard that already bit the alliance restore).
static func _serialize_stats_foes(foes: Dictionary) -> Dictionary:
	var out: Dictionary = {}
	for pid in foes:
		var inner: Dictionary = {}
		for foe in foes[pid]:
			inner[str(foe)] = (foes[pid][foe] as Dictionary).duplicate()
		out[str(pid)] = inner
	return out


static func _deserialize_stats_foes(d: Dictionary) -> Dictionary:
	var out: Dictionary = {}
	for pkey in d:
		var inner: Dictionary = {}
		for fkey in d[pkey]:
			var entry: Dictionary = {}
			for k in d[pkey][fkey]:
				entry[k] = int(d[pkey][fkey][k])   # JSON floats — these are counters
			inner[int(fkey)] = entry
		out[int(pkey)] = inner
	return out


## FUT-48 SC-24: {player_id: {"taken"|"lost": {foe_id: count}}}. The middle level is already a
## string ("taken"/"lost"); the outer and inner ones are ints and have to be cast back, or a float
## key silently misses every lookup.
static func _serialize_stats_territory(terr: Dictionary) -> Dictionary:
	var out: Dictionary = {}
	for pid in terr:
		var side_out: Dictionary = {}
		for side in terr[pid]:
			var inner: Dictionary = {}
			for foe in terr[pid][side]:
				inner[str(foe)] = int(terr[pid][side][foe])
			side_out[str(side)] = inner
		out[str(pid)] = side_out
	return out


static func _deserialize_stats_territory(d: Dictionary) -> Dictionary:
	var out: Dictionary = {}
	for pkey in d:
		var side_out: Dictionary = {"taken": {}, "lost": {}}
		for side in d[pkey]:
			var inner: Dictionary = {}
			for fkey in d[pkey][side]:
				inner[int(fkey)] = int(d[pkey][side][fkey])
			side_out[str(side)] = inner
		out[int(pkey)] = side_out
	return out


## FUT-48: {player_id: [entry, ...]} with string keys, like system_memory (JSON has no int keys).
static func _serialize_stats_history(hist: Dictionary) -> Dictionary:
	var out: Dictionary = {}
	for pid in hist:
		out[str(pid)] = (hist[pid] as Array).duplicate(true)
	return out


static func _deserialize_stats_history(d: Dictionary) -> Dictionary:
	var out: Dictionary = {}
	for pkey in d:
		var series: Array = []
		for e in d[pkey]:
			var entry: Dictionary = (e as Dictionary).duplicate(true)
			# JSON turns every number into a float; `turn` is compared for gaps and equality, so it
			# has to come back as an int (see the float/int hazard in main._normalize_alliances).
			entry["turn"] = int(entry.get("turn", -1))
			series.append(entry)
		out[int(pkey)] = series
	return out


static func _serialize_system_memory(system_memory: Dictionary) -> Dictionary:
	var out: Dictionary = {}
	for pid in system_memory:
		var inner: Dictionary = {}
		for sid in system_memory[pid]:
			inner[str(sid)] = system_memory[pid][sid].duplicate(true)
		out[str(pid)] = inner
	return out


## ⚠ Die Schluessel sind SPIELER-IDs. Ueber JSON werden sie zu Strings, und `.has(pid)` mit einem
## int findet danach nichts — still, ohne Fehler. Darum beim Laden zurueck auf int.
static func _serialize_pending_reports(reports: Dictionary) -> Dictionary:
	var out: Dictionary = {}
	for pid in reports:
		out[str(pid)] = (reports[pid] as Array).duplicate(true)
	return out


static func _deserialize_pending_reports(d: Dictionary) -> Dictionary:
	var out: Dictionary = {}
	for pkey in d:
		out[int(pkey)] = (d[pkey] as Array).duplicate(true)
	return out


## ⚠ Die WERTE muessen wieder int werden, nicht nur die Schluessel.
##
## JSON kennt nur eine Zahl: `fighter_count: 26` kommt als 26.0 zurueck. Numerisch ist das egal —
## aber die KI unterscheidet an sieben Stellen mit `x is int`, ob sie eine Staerke KENNT oder nur
## `"?"` erinnert (`_deserialize` laesst den String in Ruhe). Ein Float ist kein int, also galt nach
## jedem Laden jede erinnerte Feindstaerke als unbekannt, und die KI rechnete mit ihren Ersatzwerten
## (5 Jaeger bzw. 0.0) statt mit dem, was sie gesehen hatte. Still, ohne Fehlermeldung, in JEDEM
## geladenen Spielstand — gefunden ueber den Schnappschuss-Replay (ToDo #182), der nach einer
## Kampfrunde andere Zuege erzeugte als die Originalpartie.
const _MEMORY_INT_FIELDS := ["owner_id", "fighter_count", "bomber_count", "battery_count",
	"seen_turn"]

static func _deserialize_system_memory(d: Dictionary) -> Dictionary:
	var out: Dictionary = {}
	for pkey in d:
		var inner: Dictionary = {}
		for skey in d[pkey]:
			var entry: Dictionary = (d[pkey][skey] as Dictionary).duplicate(true)
			for f in _MEMORY_INT_FIELDS:
				if entry.has(f) and typeof(entry[f]) == TYPE_FLOAT:
					entry[f] = int(entry[f])
			inner[int(skey)] = entry
		out[int(pkey)] = inner
	return out


# ── Fleet Blip Memory ──────────────────────────────────────────────────────────
# Structure: { fleet_key (String) : { px, py, turn, size_hint, owner_id } }
# Vector2 pos is stored as two floats px/py for JSON compatibility.

static func _serialize_fleet_blip_memory(mem: Dictionary) -> Dictionary:
	var out: Dictionary = {}
	for key in mem:
		var e: Dictionary = mem[key]
		out[key] = {
			"px": e["pos"].x,
			"py": e["pos"].y,
			"turn": e["turn"],
			"size_hint": e.get("size_hint", ""),
			"owner_id": e.get("owner_id", -1),
		}
	return out


static func _deserialize_fleet_blip_memory(d: Dictionary, min_turn: int) -> Dictionary:
	var out: Dictionary = {}
	for key in d:
		var e: Dictionary = d[key]
		var turn: int = int(e["turn"])
		if turn < min_turn:
			continue  # Too old — would be purged anyway on next FoW update
		out[key] = {
			"pos": Vector2(float(e["px"]), float(e["py"])),
			"turn": turn,
			"size_hint": str(e.get("size_hint", "")),
			"owner_id": int(e.get("owner_id", -1)),
		}
	return out
