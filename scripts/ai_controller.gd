class_name AiController
extends RefCounted

## AI controller that makes decisions for computer-controlled players.
## Uses only fog-of-war information (system_memory) — no cheating.
##
## State dictionary keys:
##   player_id, tactic, owned_systems, known_systems, my_fleets, all_systems,
##   player_mem, depleted_systems, attack_target_id, attack_target_age,
##   expansion_stall_turns, new_ai_state,
##   force_ratio_modifier, nemesis_id, defensive_mode,
##   damaged_systems, failed_attacks, recently_attacked,
##   buildup_warnings, buildup_mode, buildup_target_id, buildup_since,
##   contested_systems, cumulative_prod_damage, reconquest_targets,
##   own_dominance, dominant_enemy_id, rebel_systems, enemy_ring_systems
## Result: patrol_orders added to execute_turn output (I1)


## AI tuning constants — bomber strike package
const BOMBER_STRIKE_MIN_BOMBERS: int = 15          # Min bombers to trigger strike
const BOMBER_STRIKE_MIN_TARGET_BATTERIES: int = 3  # Min enemy batteries to be worth striking
const BOMBER_STRIKE_FOLLOW_UP_DELAY: int = 8       # Turns after strike before fighter follow-up

## AI tuning constants — gift fleets (Phase D / AL-50)
const GIFT_GARRISON_THRESHOLD: int = 8   # Ally system garrison below this triggers a gift
const GIFT_SURPLUS_MIN: int = 20         # AI source must have at least this many fighters
const GIFT_AMOUNT: int = 10              # Fighters to send as a gift per turn

## FUT-35: Cap outgoing fighters from owned contested systems so they keep a minimum garrison.
## Near rotation (within CONTESTED_ADVANCE_NOTICE_TURNS), keep all fighters (don't send any out).
static func _protect_contested_garrisons(state: Dictionary, fleet_orders: Array) -> void:
	var contested_ids: Array = state.get("contested_ids", [])
	if contested_ids.is_empty():
		return
	var sys_map: Dictionary = {}
	for sys in state["owned_systems"]:
		sys_map[sys.system_id] = sys
	var turn: int = state.get("current_turn", 0)
	var rot_turn: int = state.get("next_contested_rotation_turn", 0)
	var near_rotation: bool = rot_turn > 0 and (rot_turn - turn) <= ShipTypes.CONTESTED_ADVANCE_NOTICE_TURNS
	for order in fleet_orders:
		var src_id: int = order.get("source_id", -1)
		if not contested_ids.has(src_id) or not sys_map.has(src_id):
			continue
		var sys = sys_map[src_id]
		var min_keep: int = sys.fighter_count if near_rotation else ShipTypes.AI_CONTESTED_HOLD_GARRISON
		var max_send: int = max(0, sys.fighter_count - min_keep)
		if order.get("fighters", 0) > max_send:
			order["fighters"] = max_send


## FUT-35: Override production to FIGHTERS on owned contested systems with low garrison.
static func _boost_contested_production(state: Dictionary, production_changes: Array) -> void:
	var contested_ids: Array = state.get("contested_ids", [])
	if contested_ids.is_empty():
		return
	for sys in state["owned_systems"]:
		if not contested_ids.has(sys.system_id):
			continue
		if sys.fighter_count >= ShipTypes.AI_CONTESTED_HOLD_GARRISON:
			continue
		# Find existing production change for this system and override it, or append one
		var found: bool = false
		for pc in production_changes:
			if pc["system_id"] == sys.system_id:
				pc["mode"] = StarSystem.ProductionMode.FIGHTERS
				found = true
				break
		if not found:
			production_changes.append({"system_id": sys.system_id, "mode": StarSystem.ProductionMode.FIGHTERS})


## Main entry point: returns {"production_changes": [...], "fleet_orders": [...], "station_actions": [...], "patrol_orders": [...], "intercept_orders": [...], "ai_state": {...}, "diplomacy_actions": [...]}
static func execute_turn(player_id: int, tactic: int,
						 p_systems: Array, fleets: Array,
						 p_system_memory: Dictionary,
						 p_shield_lines: Array = [],
						 p_shield_activations: Array = [],
						 p_stations: Array = [],
						 p_ai_state: Dictionary = {},
						 p_combat_reports: Array = [],
						 p_current_turn: int = 0,
						 p_alliances: Array = [],
						 p_negotiations: Array = [],
						 p_players_info: Array = [],
						 p_contested_ids: Array = [],
						 p_next_contested_rotation_turn: int = 0,
						 p_victory_condition: String = "conquest",
						 p_allied_victory: bool = false) -> Dictionary:
	var state = _build_state(player_id, tactic, p_systems, fleets, p_system_memory,
							 p_shield_lines, p_shield_activations, p_stations,
							 p_ai_state, p_combat_reports, p_current_turn,
							 p_alliances, p_negotiations, p_players_info)
	state["contested_ids"] = p_contested_ids
	state["next_contested_rotation_turn"] = p_next_contested_rotation_turn
	state["victory_condition"] = p_victory_condition  # TODO-92: so the AI can betray to win when needed
	state["allied_victory"] = p_allied_victory

	# Staggered attack: carry forward still-pending scheduled attacks; collect due ones
	var incoming_scheduled: Array = p_ai_state.get("scheduled_attacks", [])
	var due_orders: Array = []
	state["new_ai_state"]["scheduled_attacks"] = []
	for attack in incoming_scheduled:
		if attack.get("departure_turn", 0) <= p_current_turn:
			due_orders.append(attack)
		else:
			state["new_ai_state"]["scheduled_attacks"].append(attack)

	var result: Dictionary
	if _should_early_expand(state):
		state["new_ai_state"]["phase"] = "early"
		result = _execute_early_expansion(state)
	# Diplomatic restraint: under simultaneous attack from 2+ players → defensive mode
	# BALANCED is excluded: V4 (garrison 12) + C1 (counter-attack) already handle this;
	# falling back to Fortress caused runaway battery building on all systems.
	elif state.get("defensive_mode", false) and tactic != Player.AiTactic.FORTRESS and tactic != Player.AiTactic.BALANCED and tactic != Player.AiTactic.BOMBER:
		state["new_ai_state"]["phase"] = "defensive"
		result = _execute_fortress(state)
	# H5: rebellion consolidation — dominance at threshold or rebellions occurring.
	# Fortress is always well-fortified and attacks from strength — no H5 override.
	# Balanced is excluded: its own threat_response (garrison 12) + counter-attack already
	# handle rebellion pressure; consolidation's 3.0 attack threshold causes severe hoarding.
	# Rush and Economy get tactic-appropriate variants (lighter garrison/battery caps).
	elif state.get("consolidation_mode", false) and tactic != Player.AiTactic.FORTRESS and tactic != Player.AiTactic.BALANCED and tactic != Player.AiTactic.BOMBER:
		state["new_ai_state"]["phase"] = "consolidation"
		result = _execute_consolidation(state)
	elif tactic == Player.AiTactic.RUSH:
		state["new_ai_state"]["phase"] = "rush"
		result = _execute_rush(state)
	elif tactic == Player.AiTactic.FORTRESS:
		state["new_ai_state"]["phase"] = "fortress"
		result = _execute_fortress(state)
	elif tactic == Player.AiTactic.ECONOMY:
		state["new_ai_state"]["phase"] = "economy"
		result = _execute_economy(state)
	elif tactic == Player.AiTactic.BALANCED:
		result = _execute_balanced(state)
	elif tactic == Player.AiTactic.BOMBER:
		state["new_ai_state"]["phase"] = "bomber"
		result = _execute_bomber(state)
	else:
		state["new_ai_state"]["phase"] = "idle"
		result = {"production_changes": [], "fleet_orders": []}

	# Contested systems: garrison protection + production override (all tactics)
	if not result.has("production_changes"):
		result["production_changes"] = []
	_protect_contested_garrisons(state, result.get("fleet_orders", []))
	_boost_contested_production(state, result["production_changes"])

	# H3: reconquer own rebel systems — highest priority across all tactics
	if not result.has("fleet_orders"):
		result["fleet_orders"] = []
	_add_rebel_reconquest_orders(state, result["fleet_orders"], 6)

	# Staggered attack: add due orders (validate source still belongs to us)
	for order in due_orders:
		var src_id: int = order.get("source_id", -1)
		if src_id >= 0 and src_id < state["all_systems"].size():
			if state["all_systems"][src_id].owner_id == state["player_id"]:
				result["fleet_orders"].append(order)

	# I1: frontier patrol orders — disabled for AI (FoW via system_memory makes
	# early-warning redundant; intercepts also disabled, so patrol has no effective
	# use for AI). Scouting patrols to unknown regions are the exception (FUT-31).
	if not result.has("patrol_orders"):
		result["patrol_orders"] = []
	_add_scouting_orders(state, result["patrol_orders"])

	# J1: intercept orders — disabled for AI (no evidence of effectiveness, wastes fighters)
	result["intercept_orders"] = []

	# Add station-related orders (all tactics)
	if not result.has("station_actions"):
		result["station_actions"] = []
	_add_station_orders(state, result)

	# D1: gift fleets to struggling allies (AL-50 AI logic)
	_add_gift_fleet_orders(state, result["fleet_orders"])

	# Snapshot current memory for next turn's FoW delta, then return persistent state
	state["new_ai_state"]["prev_system_memory"] = state["player_mem"].duplicate(true)
	result["ai_state"] = state["new_ai_state"]
	# AL-59–AL-68: diplomacy actions computed by _compute_diplomacy_actions (Phase B/C/D)
	result["diplomacy_actions"] = _compute_diplomacy_actions(state, tactic)

	return result


## Build state dictionary from raw game data
static func _build_state(player_id: int, tactic: int,
						 p_systems: Array, fleets: Array,
						 p_system_memory: Dictionary,
						 p_shield_lines: Array = [],
						 p_shield_activations: Array = [],
						 p_stations: Array = [],
						 p_ai_state: Dictionary = {},
						 p_combat_reports: Array = [],
						 p_current_turn: int = 0,
						 p_alliances: Array = [],
						 p_negotiations: Array = [],
						 p_players_info: Array = []) -> Dictionary:
	var owned: Array = []
	for system in p_systems:
		if system.owner_id == player_id:
			owned.append(system)
	var known: Array = []
	var player_mem: Dictionary = p_system_memory.get(player_id, {})
	for system_id in player_mem:
		var mem = player_mem[system_id]
		var sys = p_systems[system_id]
		if sys.owner_id != player_id:
			known.append({
				"system_id": system_id,
				"owner_id": mem.get("owner_id", -1),
				"fighter_count": mem.get("fighter_count", "?"),
				"bomber_count": mem.get("bomber_count", 0),
				"battery_count": mem.get("battery_count", -1),
				"has_batteries": mem.get("has_batteries", false),
				"position": sys.position,
				"production_rate": sys.production_rate,
				"is_rebel": sys.is_rebel,
				"seen_turn": mem.get("seen_turn", -1),  # FUT-49 §6: intel age, for the situation block
			})

	var my_fleets: Array = []
	for fleet in fleets:
		if fleet.owner_id == player_id:
			my_fleets.append(fleet)

	# Categorize stations
	var own_stations: Array = []
	var enemy_stations: Array = []
	for station in p_stations:
		if station["owner_id"] == player_id:
			own_stations.append(station)
		elif player_id in station["discovered_by"]:
			enemy_stations.append(station)

	# ── Persistent AI state ───────────────────────────────────────────────────
	var prev_mem: Dictionary = p_ai_state.get("prev_system_memory", {})

	# FoW delta: detect enemy systems that likely sent a fleet (fighters dropped > 40 %)
	var depleted_systems: Dictionary = {}
	for sid_var in prev_mem:
		var sid: int = int(str(sid_var))
		if sid >= p_systems.size():
			continue
		var dep_sys = p_systems[sid]
		if dep_sys.owner_id == player_id or dep_sys.owner_id < 0:
			continue
		var prev: Dictionary = prev_mem[sid_var]
		var cur: Dictionary = player_mem.get(sid, {})
		if cur.is_empty():
			continue
		var prev_f = prev.get("fighter_count", "?")
		var cur_f = cur.get("fighter_count", "?")
		if prev_f is int and cur_f is int and prev_f > 5:
			if float(cur_f) < float(prev_f) * 0.6:
				depleted_systems[sid] = {
					"ratio": float(cur_f) / max(1.0, float(prev_f)),
					"departed": prev_f - cur_f,
				}

	# Persistent attack target: validate and increment age
	# A2: discard if in failed_attacks (a previous attack failed there)
	var stored_target: int = p_ai_state.get("attack_target_id", -1)
	var stored_age: int = p_ai_state.get("attack_target_age", 0)
	var attack_target_id: int = -1
	var attack_target_age: int = 0
	var _early_failed: Dictionary = {}
	for sid_var in p_ai_state.get("failed_attacks", {}):
		_early_failed[int(str(sid_var))] = true
	if stored_target >= 0 and stored_age < 5 and not _early_failed.has(stored_target):
		for k in known:
			if k["system_id"] == stored_target and k["owner_id"] >= 0 and k["owner_id"] != player_id:
				attack_target_id = stored_target
				attack_target_age = stored_age + 1
				break

	# Expansion stall: increments when owned count doesn't grow
	var owned_count: int = owned.size()
	var owned_count_last: int = p_ai_state.get("owned_count_last", 0)
	var expansion_stall_turns: int = p_ai_state.get("expansion_stall_turns", 0)
	if owned_count > 0 and owned_count <= owned_count_last:
		expansion_stall_turns += 1
	else:
		expansion_stall_turns = 0

	# S1: stalemate pressure — after 10 stall turns, attack thresholds scale down toward 0.5
	# (over the next 40 turns). Breaks mutual deterrence between entrenched opponents.
	var stalemate_scale: float = maxf(0.5, 1.0 - maxf(0.0, float(expansion_stall_turns - 10)) / 40.0)

	# B1: detect enemy systems rapidly building up forces (potential incoming attack)
	var buildup_warnings: Dictionary = {}
	for sid_var in player_mem:
		var sid: int = int(str(sid_var))
		if sid >= p_systems.size():
			continue
		var bup_sys = p_systems[sid]
		if bup_sys.owner_id == player_id or bup_sys.owner_id < 0:
			continue
		# Look up prev_mem — handle string/int key ambiguity after JSON round-trip
		var prev_bup: Dictionary = {}
		if prev_mem.has(sid):
			prev_bup = prev_mem[sid]
		elif prev_mem.has(str(sid)):
			prev_bup = prev_mem[str(sid)]
		if prev_bup.is_empty():
			continue
		var prev_f_b = prev_bup.get("fighter_count", "?")
		var cur_f_b = player_mem[sid_var].get("fighter_count", "?")
		if prev_f_b is int and cur_f_b is int:
			var growth: int = cur_f_b - prev_f_b
			if growth > 10:
				buildup_warnings[sid] = growth

	# C2: track systems that changed owner between our FoW observations (contested)
	var contested_systems: Dictionary = p_ai_state.get("contested_systems", {}).duplicate()
	for sid_var in player_mem:
		var sid: int = int(str(sid_var))
		if sid >= p_systems.size():
			continue
		var prev_c: Dictionary = {}
		if prev_mem.has(sid):
			prev_c = prev_mem[sid]
		elif prev_mem.has(str(sid)):
			prev_c = prev_mem[str(sid)]
		if prev_c.is_empty():
			continue
		var prev_owner = prev_c.get("owner_id", -2)
		var cur_owner = player_mem[sid_var].get("owner_id", -2)
		if prev_owner != cur_owner and prev_owner >= 0 and cur_owner >= 0:
			contested_systems[sid] = contested_systems.get(sid, 0) + 1

	# Bomber batch timing: tracks rounds each system has been in BOMBERS mode
	var bomber_mode_rounds: Dictionary = p_ai_state.get("bomber_mode_rounds", {}).duplicate()

	# B2: coordinated buildup state (build forces before committing to a big attack)
	var buildup_mode: bool = p_ai_state.get("buildup_mode", false)
	var buildup_target_id: int = p_ai_state.get("buildup_target_id", -1)
	var buildup_since: int = p_ai_state.get("buildup_since", 0)

	# ── Combat-derived state (force ratios, nemesis, defensive mode) ──────────
	var cds: Dictionary = _compute_combat_derived_state(player_id, p_combat_reports, p_ai_state)

	# ⚠ ToDo #105 — AL-63's cooldown must be CARRIED FORWARD. `new_ai_state` is a fresh literal every
	# turn, and `alliance_cooldowns` was only ever read from and written to THAT dict (three readers, one
	# writer), never seeded from the previous turn. So a cooldown survived exactly one decision and was
	# then discarded — the rule has never worked, for the heuristic any more than for the LLM. The keys
	# are normalised to int on the way in: a dictionary that has been through a save file comes back with
	# float keys, and `has()`/`in` then silently miss (the same JSON hazard as the alliance restore).
	var carried_cooldowns: Dictionary = {}
	for k in p_ai_state.get("alliance_cooldowns", {}):
		carried_cooldowns[int(k)] = int(p_ai_state["alliance_cooldowns"][k])
	var carried_refusals: Dictionary = {}
	for k in p_ai_state.get("refused_by", {}):
		carried_refusals[int(str(k))] = int(p_ai_state["refused_by"][k])

	# ToDo #178 — MITGETRAGEN, aus demselben Grund wie die beiden Nachbarn: `new_ai_state` ist ein
	# frisches Literal je Runde, und was hier nicht steht, ist naechste Runde weg. Genau so war AL-63
	# sein ganzes Leben lang wirkungslos (#105). Ohne diese Zeile wuerde die Ein-Gegenangebot-Grenze nie
	# greifen, weil der Merker jede Runde verschwaende — und das Ping-Pong aus #143 waere zurueck.
	#
	# Schluessel sind negotiation_ids (Strings, ueberleben JSON unveraendert). Alte Eintraege fallen
	# heraus: eine Verhandlung lebt hoechstens `ALLIANCE_NEGOTIATION_TURNS` Runden, danach ist der
	# Merker Ballast.
	var carried_countered: Dictionary = {}
	for _nk in p_ai_state.get("countered_negs", {}):
		var _nt: int = int(p_ai_state["countered_negs"][_nk])
		if p_current_turn - _nt <= ShipTypes.ALLIANCE_NEGOTIATION_TURNS * 2:
			carried_countered[str(_nk)] = _nt
	var new_ai_state: Dictionary = {
		"countered_negs": carried_countered,
		"alliance_cooldowns": carried_cooldowns,
		# ToDo #139 — carried for the same reason and with the same float-key normalisation: a fresh literal
		# every turn is how AL-63 was a no-op for its whole life (#105, hole 2).
		"refused_by": carried_refusals,
		# ToDo #106 — carried so the gate can ask whether dominance ROSE, not merely whether it is high.
		# Same omission shape as the cooldown: written by the LLM path into ai_state, never seeded back.
		"llm_prev_dominance": float(p_ai_state.get("llm_prev_dominance", -1.0)),
		# ToDo #120 — same carry, same reason: the entry-side pressure needs last turn's figures to
		# report a CHANGE. -1 means "no history yet" and reports nothing, which is right on turn 1.
		"llm_prev_fronts": int(p_ai_state.get("llm_prev_fronts", -1)),
		"llm_prev_free_near": int(p_ai_state.get("llm_prev_free_near", -1)),
		"llm_prev_ally": p_ai_state.get("llm_prev_ally", {}),  # ToDo #123 — per-partner, same carry
		# ToDo #163 — how many players were alive last turn. The field NARROWING is an event; "three left"
		# is a state that then stands for the rest of the game, and a standing line is measured inert
		# (#120/#123). -1 means no history and reports nothing.
		"llm_prev_alive": int(p_ai_state.get("llm_prev_alive", -1)),
		"attack_target_id": attack_target_id,
		"attack_target_age": attack_target_age,
		"expansion_stall_turns": expansion_stall_turns,
		"stalemate_scale": stalemate_scale,
		"owned_count_last": owned_count,
		"bomber_mode_rounds": bomber_mode_rounds,
		"prev_system_memory": {},  # Populated at end of execute_turn
		"force_ratio_history": cds["force_ratio_history"],
		"force_ratio_modifier": cds["force_ratio_modifier"],
		"attacker_history": cds["attacker_history"],
		"recent_attackers": cds["recent_attackers"],
		"damaged_systems": cds["damaged_systems"],
		"failed_attacks": cds["failed_attacks"],
		"recently_attacked": cds["recently_attacked"],
		"buildup_warnings": buildup_warnings,
		"buildup_mode": buildup_mode,
		"buildup_target_id": buildup_target_id,
		"buildup_since": buildup_since,
		"contested_systems": contested_systems,
		"cumulative_prod_damage": cds["cumulative_prod_damage"],
		"reconquest_targets": cds["reconquest_targets"],
		"attack_count": cds["attack_count"],
		"turns_without_attack": p_ai_state.get("turns_without_attack", 0),
		"scheduled_attacks": [],  # Populated in execute_turn (staggered coordinated attack)
	}

	# ToDo #159 — THE ALLY BASELINE: how far ahead this partner ALREADY WAS on the first turn the pact
	# existed. `outgrows_me` compares against it instead of against nothing, so the rule finally measures
	# what its own comment always claimed — "an ally that KEEPS PULLING AHEAD".
	#
	# ⚠ Why it has to exist at all. Shared vision is the alliance's main benefit (AL-48/AL-49), and the
	# rule counts the partner's SEEN systems. Measured over 1600 games: 97 % of terminations are
	# `outgrows_me`, 751 of them at a pact age of exactly 1, and at that moment the ally is fully visible
	# in 99 % of cases while it was only partly visible when the offer was judged (median 2 seen of 3).
	# The ally did not grow — it became visible, and the pact is what revealed it. No entry gate can catch
	# that: it would need information that exists only after signing.
	#
	# Recomputed from the CURRENT alliance list every turn, so a dissolved pact drops its baseline and a
	# re-formed one starts a new — no stale entry can survive a break.
	# ⚠ `int(str(k))` — a save round-trip turns integer keys into floats, and 1 and 1.0 are different
	# dictionary keys while `==` still says they are equal (the hazard that hit resume_from_save()).
	var ally_baseline: Dictionary = {}
	var prev_baseline: Dictionary = {}
	for bk in p_ai_state.get("ally_baseline", {}):
		prev_baseline[int(str(bk))] = float(p_ai_state["ally_baseline"][bk])
	for al_b in p_alliances:
		if str(al_b.get("status", "")) == "dissolved":
			continue
		var b_a: int = int(al_b.get("player_a", -1))
		var b_b: int = int(al_b.get("player_b", -1))
		if b_a != player_id and b_b != player_id:
			continue
		var b_other: int = b_b if b_a == player_id else b_a
		if prev_baseline.has(b_other):
			ally_baseline[b_other] = prev_baseline[b_other]
			continue
		var b_theirs: int = 0
		for b_k in known:
			if int(b_k.get("owner_id", -1)) == b_other:
				b_theirs += 1
		ally_baseline[b_other] = (float(b_theirs) / float(owned.size())) if owned.size() > 0 else 0.0
	new_ai_state["ally_baseline"] = ally_baseline

	# H1/H2: compute approximate dominance and identify dominant enemy
	var dom_info: Dictionary = _compute_dominance_info(player_id, owned, known)
	var own_dominance: float = dom_info["own"]
	var dominant_enemy_id: int = dom_info["dominant_enemy_id"]

	# H3: identify own rebel systems for reconquest
	var rebel_systems: Array = []
	for sys in owned:
		if sys.is_rebel:
			rebel_systems.append(sys.system_id)

	# H5: rebellion pressure — accumulates when rebellions occur this turn,
	# decays when dominance is safely below the rebellion threshold.
	var _had_rebellion_this_turn: bool = false
	for _cr in p_combat_reports:
		if _cr.get("is_rebellion", false):
			_had_rebellion_this_turn = true
			break
	var rebellion_pressure: int = p_ai_state.get("rebellion_pressure", 0)
	if _had_rebellion_this_turn:
		rebellion_pressure = mini(rebellion_pressure + 2, 10)
	elif own_dominance < ShipTypes.REBELLION_DOMINANCE_FACTOR * 0.85:
		rebellion_pressure = maxi(0, rebellion_pressure - 1)
	var consolidation_mode: bool = (
		own_dominance >= ShipTypes.REBELLION_DOMINANCE_FACTOR or rebellion_pressure >= 3
	)
	new_ai_state["rebellion_pressure"] = rebellion_pressure

	# I3: identify enemy systems that are part of a ring (connected to ≥2 enemy shield lines)
	var enemy_ring_systems: Dictionary = {}
	var enemy_line_count: Dictionary = {}
	for line in p_shield_lines:
		if line["owner_id"] == player_id:
			continue
		for sid in [line["system_a"], line["system_b"]]:
			enemy_line_count[sid] = enemy_line_count.get(sid, 0) + 1
	for sid in enemy_line_count:
		if enemy_line_count[sid] >= 2:
			enemy_ring_systems[sid] = true

	return {
		"player_id": player_id,
		"tactic": tactic,
		"owned_systems": owned,
		"known_systems": known,
		"my_fleets": my_fleets,
		"all_systems": p_systems,
		"all_stations": p_stations,
		"shield_lines": p_shield_lines,
		"shield_activations": p_shield_activations,
		"own_stations": own_stations,
		"enemy_stations": enemy_stations,
		"player_mem": player_mem,
		"depleted_systems": depleted_systems,
		"attack_target_id": attack_target_id,
		"attack_target_age": attack_target_age,
		"expansion_stall_turns": expansion_stall_turns,
		"force_ratio_modifier": cds["force_ratio_modifier"],
		"nemesis_id": cds["nemesis_id"],
		"own_dominance": own_dominance,
		"dominant_enemy_id": dominant_enemy_id,
		"rebel_systems": rebel_systems,
		"enemy_ring_systems": enemy_ring_systems,
		"defensive_mode": cds["defensive_mode"],
		"damaged_systems": cds["damaged_systems"],
		"failed_attacks": cds["failed_attacks"],
		"recently_attacked": cds["recently_attacked"],
		"buildup_warnings": buildup_warnings,
		"buildup_mode": buildup_mode,
		"buildup_target_id": buildup_target_id,
		"buildup_since": buildup_since,
		"contested_systems": contested_systems,
		"cumulative_prod_damage": cds["cumulative_prod_damage"],
		"reconquest_targets": cds["reconquest_targets"],
		"attack_count": cds["attack_count"],
		"turns_without_attack": p_ai_state.get("turns_without_attack", 0),
		"consolidation_mode": consolidation_mode,
		"rebellion_pressure": rebellion_pressure,
		"current_turn": p_current_turn,
		"new_ai_state": new_ai_state,
		"alliances": p_alliances,
		"negotiations": p_negotiations,
		"players_info": p_players_info,
	}


## Derive force-ratio modifier, nemesis tracking, and defensive-mode flag from
## the player's combat reports since the last turn.
##
## force_ratio_modifier: added to required attack ratio (cautious when losing a lot)
## nemesis_id: enemy player who attacked us most (target priority)
## defensive_mode: true when 2+ distinct players attacked us this turn
static func _compute_combat_derived_state(player_id: int,
										  p_combat_reports: Array,
										  p_ai_state: Dictionary) -> Dictionary:
	var history: Array = p_ai_state.get("force_ratio_history", []).duplicate()
	var attacker_history: Dictionary = p_ai_state.get("attacker_history", {}).duplicate()
	var active_aggressors: Array = []
	# ToDo #152 — who is attacking me NOW, as a TTL that ages out. `attacker_history` beside it keeps the
	# lifetime count, because the two answer different questions: this one vetoes a pact, that one lowers
	# the patience inside it. ⚠ `int(str(k))` for the same reason the dicts below use it — after a JSON
	# round-trip the keys come back as floats and 1 is not 1.0 to a Dictionary.
	var recent_attackers: Dictionary = {}
	for aid_var in p_ai_state.get("recent_attackers", {}):
		var attl: int = int(p_ai_state["recent_attackers"][aid_var]) - 1
		if attl > 0:
			recent_attackers[int(str(aid_var))] = attl

	# Decay TTL-based memory dicts (carry over entries with remaining lifetime)
	var damaged_systems: Dictionary = {}
	for sid_var in p_ai_state.get("damaged_systems", {}):
		var ttl: int = p_ai_state["damaged_systems"][sid_var] - 1
		if ttl > 0:
			damaged_systems[int(str(sid_var))] = ttl
	var failed_attacks: Dictionary = {}
	for sid_var in p_ai_state.get("failed_attacks", {}):
		var ttl: int = p_ai_state["failed_attacks"][sid_var] - 1
		if ttl > 0:
			failed_attacks[int(str(sid_var))] = ttl
	var recently_attacked: Dictionary = {}
	for sid_var in p_ai_state.get("recently_attacked", {}):
		var ttl: int = p_ai_state["recently_attacked"][sid_var] - 1
		if ttl > 0:
			recently_attacked[int(str(sid_var))] = ttl
	# C4: cumulative count of how many times each of our systems was attacked
	var attack_count: Dictionary = {}
	for sid_var in p_ai_state.get("attack_count", {}):
		attack_count[int(str(sid_var))] = mini(p_ai_state["attack_count"][sid_var], 5)

	for report in p_combat_reports:
		var att_id: int = report.get("attacker_id", -1)
		var def_id: int = report.get("defender_id", -1)
		var winner: int = report.get("winner_id", -1)
		var sid: int = report.get("system_id", -1)

		# Track our own attack outcomes for force ratio adaptation
		if att_id == player_id:
			var sent: int = report.get("attacker_fighters", 0) + report.get("attacker_bombers", 0)
			var target_str: float = float(report.get("defender_fighters", 0) + report.get("defender_bombers", 0))
			var won: bool = (winner == player_id)
			history.append({"sent": sent, "target_strength": target_str, "won": won})

			# A1: record systems we damaged — prioritize follow-up attacks
			# F4: TTL=4 (was 3) so damage bonus survives through a second bomber batch cycle
			if sid >= 0:
				var prod_dmg: int = report.get("production_damage", 0)
				var def_losses: int = report.get("defender_fighter_losses", 0) + report.get("defender_bomber_losses", 0)
				if prod_dmg > 0 or def_losses >= 5:
					damaged_systems[sid] = 4

			# A2: record systems where our attack failed — avoid repeating.
			# Threshold ≥10: small probes don't block a target; TTL=3 allows buildup cycles.
			if sid >= 0 and winner != player_id:
				if sent >= 10:
					failed_attacks[sid] = 3

		# Nemesis tracking: record who attacked us
		if def_id == player_id and att_id >= 0:
			attacker_history[att_id] = attacker_history.get(att_id, 0) + 1
			recent_attackers[att_id] = ShipTypes.ALLY_ATTACK_VETO_TURNS
			if att_id not in active_aggressors:
				active_aggressors.append(att_id)

			# A3: record our own systems that were attacked — keep them in threat memory
			# G2: TTL=3 (was 2) so memory outlasts multi-round reinforcement travel time
			if sid >= 0:
				recently_attacked[sid] = 3
				# C4: increment how many times this system has been attacked
				attack_count[sid] = attack_count.get(sid, 0) + 1

	# Keep only the last 5 attack outcomes
	while history.size() > 5:
		history.remove_at(0)

	# Force ratio modifier: be more cautious after repeated losses, more aggressive after wins
	var stored_modifier: float = p_ai_state.get("force_ratio_modifier", 0.0)
	var losses: int = 0
	var wins: int = 0
	for h in history:
		if h["won"]:
			wins += 1
		else:
			losses += 1
	if losses >= 3:
		stored_modifier += 0.2
	if wins >= 4:
		stored_modifier -= 0.1
	stored_modifier = clampf(stored_modifier, 0.0, 0.6)

	# Nemesis: the player who attacked us most (threshold > 2 times total)
	var nemesis_id: int = -1
	var max_attacks: int = 2
	for eid in attacker_history:
		if attacker_history[eid] > max_attacks:
			max_attacks = attacker_history[eid]
			# ⚠ `int(str(eid))`, aus demselben Grund wie bei den Dicts oben: nach einem
			# JSON-Round-Trip ist der SCHLUESSEL ein String. `nemesis_id = eid` warf dann
			# "String an int" — mitten in `_compute_combat_derived_state`, das daraufhin `{}`
			# lieferte, worauf `_build_state` an `cds["force_ratio_history"]` scheiterte und
			# SELBST `{}` zurueckgab. Die KI bekam einen voellig LEEREN Zustand: keine eigenen
			# Systeme, kein Gedaechtnis. Still, in JEDEM geladenen Spielstand, und nur fuer
			# Spieler mit einem Angreifer ueber der Schwelle (> 2) — deshalb fiel es jahrelang
			# nicht auf. Gefunden ueber EINE `-1` in 109 Vorschlaegen eines Modellvergleichs.
			nemesis_id = int(str(eid))

	# Diplomatic restraint: under simultaneous multi-front attack
	var defensive_mode: bool = active_aggressors.size() >= 2

	# C1: accumulate production damage dealt to enemy systems by our bombers
	var cumulative_prod_damage: Dictionary = {}
	for sid_var in p_ai_state.get("cumulative_prod_damage", {}):
		cumulative_prod_damage[int(str(sid_var))] = p_ai_state["cumulative_prod_damage"][sid_var]
	for report in p_combat_reports:
		var att_id: int = report.get("attacker_id", -1)
		var sid: int = report.get("system_id", -1)
		var prod_dmg: int = report.get("production_damage", 0)
		if att_id == player_id and sid >= 0 and prod_dmg > 0:
			cumulative_prod_damage[sid] = cumulative_prod_damage.get(sid, 0) + prod_dmg

	# D3: track systems we lost to conquest — high-priority reconquest targets
	var reconquest_targets: Dictionary = {}
	for sid_var in p_ai_state.get("reconquest_targets", {}):
		var ttl: int = p_ai_state["reconquest_targets"][sid_var] - 1
		if ttl > 0:
			reconquest_targets[int(str(sid_var))] = ttl
	for report in p_combat_reports:
		var def_id: int = report.get("defender_id", -1)
		var winner: int = report.get("winner_id", -1)
		var sid: int = report.get("system_id", -1)
		if def_id == player_id and winner != player_id and sid >= 0:
			if report.get("conquest_occurred", false):
				reconquest_targets[sid] = 5

	return {
		"force_ratio_history": history,
		"force_ratio_modifier": stored_modifier,
		"attacker_history": attacker_history,
		"recent_attackers": recent_attackers,
		"nemesis_id": nemesis_id,
		"defensive_mode": defensive_mode,
		"damaged_systems": damaged_systems,
		"failed_attacks": failed_attacks,
		"recently_attacked": recently_attacked,
		"cumulative_prod_damage": cumulative_prod_damage,
		"reconquest_targets": reconquest_targets,
		"attack_count": attack_count,
	}


# ── Helper functions ──────────────────────────────────────────────

## H1/H2: Approximate dominance ratio for own player using FoW-visible data.
## Returns {"own": float, "dominant_enemy_id": int}.
## own = 1.0 means average power; ≥1.3 = rebellion risk. -1.0 if not enough players known.
static func _compute_dominance_info(player_id: int, owned: Array, known: Array) -> Dictionary:
	var power_by_owner: Dictionary = {}
	var own_sys_count: int = 0
	var own_combat: float = 0.0
	var own_prod: int = 0
	for sys in owned:
		if sys.is_rebel:
			continue  # Rebels don't contribute to our controlled strength
		own_sys_count += 1
		own_combat += sys.fighter_count + sys.bomber_count * (ShipTypes.BOMBER_ATTACK / ShipTypes.FIGHTER_ATTACK)
		own_prod += sys.production_rate
	power_by_owner[player_id] = own_sys_count * 4.0 + own_combat * 0.1 + own_prod * 0.5

	for k in known:
		var oid: int = k["owner_id"]
		if oid < 0 or oid == player_id:
			continue
		if not power_by_owner.has(oid):
			power_by_owner[oid] = 0.0
		var kf = k.get("fighter_count", 5)
		var kb = k.get("bomber_count", 0)
		var kprod: int = k.get("production_rate", 3)
		var k_combat: float = (kf if kf is int else 5) + (kb if kb is int else 0) * (ShipTypes.BOMBER_ATTACK / ShipTypes.FIGHTER_ATTACK)
		power_by_owner[oid] += 4.0 + k_combat * 0.1 + kprod * 0.5

	if power_by_owner.size() < 2:
		return {"own": -1.0, "dominant_enemy_id": -1}
	var total: float = 0.0
	for pid in power_by_owner:
		total += power_by_owner[pid]
	var avg: float = total / float(power_by_owner.size())
	if avg <= 0.0:
		return {"own": -1.0, "dominant_enemy_id": -1}

	var own_ratio: float = power_by_owner[player_id] / avg
	var dominant_enemy_id: int = -1
	var best_ratio: float = ShipTypes.REBELLION_DOMINANCE_FACTOR
	for pid in power_by_owner:
		if pid == player_id:
			continue
		var r: float = power_by_owner[pid] / avg
		if r > best_ratio:
			best_ratio = r
			dominant_enemy_id = pid
	return {"own": own_ratio, "dominant_enemy_id": dominant_enemy_id}


## H3: Send fleets to reconquer own rebel systems (highest priority attack targets).
static func _add_rebel_reconquest_orders(state: Dictionary, fleet_orders: Array, garrison: int) -> void:
	var rebel_systems: Array = state.get("rebel_systems", [])
	if rebel_systems.is_empty():
		return
	var ra: Dictionary = state.get("recently_attacked", {})
	for rsid in rebel_systems:
		if _has_fleet_targeting(state, rsid):
			continue
		var rebel_sys: StarSystem = state["all_systems"][rsid]
		var best_src: StarSystem = null
		var best_dist: float = INF
		for sys in state["owned_systems"]:
			if sys.is_rebel:
				continue
			if sys.fighter_count <= garrison + 4:
				continue
			if _has_fleet_targeting_from(state, sys.system_id):
				continue
			var d: float = sys.position.distance_to(rebel_sys.position)
			if d < best_dist:
				best_dist = d
				best_src = sys
		if best_src != null:
			var order: Dictionary = _build_fleet_order(best_src, rsid, 0.6, 0.0, garrison, ra)
			if not order.is_empty():
				fleet_orders.append(order)


## I1: Place patrol fleets on frontier systems to detect enemy movements early.
## Used by FORTRESS, BALANCED, ECONOMY tactics (not RUSH which is forward-offensive).
## Sends 4 fighters to a waypoint 40% of the way toward the nearest known enemy system.
static func _add_patrol_orders(state: Dictionary, patrol_orders: Array) -> void:
	var tactic: int = state["tactic"]
	if tactic == Player.AiTactic.RUSH:
		return
	# Don't waste fighters on scouting patrols when too small or under active attack
	var total_f: int = _total_fighters(state)
	if total_f < 25:
		return
	if not state.get("recently_attacked", {}).is_empty():
		return
	# Collect known enemy positions (not neutrals — they don't threaten)
	var enemies: Array = []
	for k in state["known_systems"]:
		if k["owner_id"] >= 0 and k["owner_id"] != state["player_id"]:
			enemies.append(k)
	if enemies.is_empty():
		return
	var patrol_garrison: int = 6
	for sys in state["owned_systems"]:
		if sys.is_rebel:
			continue
		if not _is_frontier(sys, state):
			continue
		if sys.fighter_count <= patrol_garrison + 4:
			continue
		# Skip if already has a patrol fleet originating from this system
		var has_patrol: bool = false
		for fleet in state["my_fleets"]:
			if fleet.is_patrol and fleet.source_system_id == sys.system_id:
				has_patrol = true
				break
		if has_patrol:
			continue
		var nearest: Dictionary = _find_nearest(sys.position, enemies)
		if nearest.is_empty():
			continue
		var waypoint: Vector2 = sys.position.lerp(nearest["position"], 0.4)
		patrol_orders.append({
			"source_id": sys.system_id,
			"waypoint": waypoint,
			"fighters": 4,
			"bombers": 0,
			"cyclic": true,
		})


## J1: Send intercept fleets when FoW delta reveals an enemy departure (≥5 fighters).
## Used by all tactics except RUSH. Places intercept point 40% of the way from the
## depleted enemy system toward our nearest owned system.
static func _add_intercept_orders(state: Dictionary, intercept_orders: Array) -> void:
	if state["tactic"] == Player.AiTactic.RUSH:
		return
	# Don't spend fighters on intercepts when too small — keep everything for defense
	if _total_fighters(state) < 20:
		return
	var depleted: Dictionary = state.get("depleted_systems", {})
	if depleted.is_empty():
		return
	var all_sys: Array = state["all_systems"]
	var intercept_garrison: int = 5
	for sid_var in depleted:
		var dep: Dictionary = depleted[sid_var]
		if dep.get("departed", 0) < 5:
			continue
		var sid: int = int(str(sid_var))
		if sid >= all_sys.size():
			continue
		var enemy_pos: Vector2 = all_sys[sid].position
		# Find nearest owned system with surplus that doesn't already have an intercept
		var best_src: StarSystem = null
		var best_dist: float = INF
		for sys in state["owned_systems"]:
			if sys.is_rebel:
				continue
			if sys.fighter_count <= intercept_garrison + 3:
				continue
			var has_intercept: bool = false
			for fleet in state["my_fleets"]:
				if fleet.is_intercept and fleet.source_system_id == sys.system_id:
					has_intercept = true
					break
			if has_intercept:
				continue
			var d: float = sys.position.distance_to(enemy_pos)
			if d < best_dist:
				best_dist = d
				best_src = sys
		if best_src == null:
			continue
		var intercept_pt: Vector2 = enemy_pos.lerp(best_src.position, 0.4)
		intercept_orders.append({
			"source_id": best_src.system_id,
			"intercept_point": intercept_pt,
			"fighters": 5,
		})


static func _find_nearest(source_pos: Vector2, candidates: Array) -> Dictionary:
	var best: Dictionary = {}
	var best_dist: float = INF
	for c in candidates:
		var pos: Vector2 = c["position"] if c is Dictionary else c.position
		var dist: float = source_pos.distance_to(pos)
		if dist < best_dist:
			best_dist = dist
			best = c
	return best


static func _get_known_neutrals(state: Dictionary) -> Array:
	var result: Array = []
	for known in state["known_systems"]:
		if known["owner_id"] < 0:
			result.append(known)
	return result


static func _get_known_enemies(state: Dictionary) -> Array:
	var result: Array = []
	for known in state["known_systems"]:
		if known["owner_id"] >= 0 and known["owner_id"] != state["player_id"]:
			result.append(known)
	return result


static func _estimate_strength(known: Dictionary) -> float:
	var fighters = known.get("fighter_count", "?")
	var bombers = known.get("bomber_count", 0)
	var bat = known.get("battery_count", -1)
	var has_bat: bool = known.get("has_batteries", false)

	var strength: float = 0.0
	if fighters is int:
		strength += fighters
	else:
		strength += known.get("production_rate", 3) * 3.0
	if bombers is int:
		strength += bombers * 1.5
	if bat >= 0:
		strength += bat * ShipTypes.BATTERY_DAMAGE_PER_ROUND
	elif has_bat:
		strength += 6.0
	return strength


static func _is_frontier(system: StarSystem, state: Dictionary) -> bool:
	for other in state["all_systems"]:
		if other.system_id == system.system_id:
			continue
		if other.owner_id == state["player_id"]:
			continue
		if system.position.distance_to(other.position) <= UniverseGenerator.MAX_SYSTEM_DISTANCE:
			return true
	return false


## True only if an enemy (not neutral) system is within range — used for battery building.
## Marauders (MARAUDER_OWNER_ID = -2) count as enemies even though their owner_id < 0.
static func _is_enemy_frontier(system: StarSystem, state: Dictionary) -> bool:
	for other in state["all_systems"]:
		if (other.owner_id <= 0 and other.owner_id != ShipTypes.MARAUDER_OWNER_ID) \
				or other.owner_id == state["player_id"]:
			continue
		if system.position.distance_to(other.position) <= UniverseGenerator.MAX_SYSTEM_DISTANCE:
			return true
	return false


static func _has_fleet_targeting(state: Dictionary, target_id: int) -> bool:
	for fleet in state["my_fleets"]:
		if fleet.target_system_id == target_id:
			return true
	return false


static func _has_fleet_targeting_from(state: Dictionary, source_id: int) -> bool:
	for fleet in state["my_fleets"]:
		if fleet.source_system_id == source_id:
			return true
	# Treat scheduled (staggered) attack systems as already committed
	for attack in state["new_ai_state"].get("scheduled_attacks", []):
		if attack.get("source_id", -1) == source_id:
			return true
	return false


## Returns true if any active patrol fleet has its waypoint within radius of pos.
## Used by _add_scouting_orders to avoid double-patrolling the same unknown region.
static func _has_patrol_near(state: Dictionary, pos: Vector2, radius: float) -> bool:
	for fleet in state["my_fleets"]:
		if fleet.is_patrol and fleet.waypoint.distance_to(pos) <= radius:
			return true
	return false


static func _weakest_enemy_player(state: Dictionary) -> int:
	var enemy_strength: Dictionary = {}
	for known in state["known_systems"]:
		var oid: int = known["owner_id"]
		if oid >= 0 and oid != state["player_id"]:
			enemy_strength[oid] = enemy_strength.get(oid, 0.0) + _estimate_strength(known)
	var weakest_id: int = -1
	var weakest_val: float = INF
	for eid in enemy_strength:
		if enemy_strength[eid] < weakest_val:
			weakest_val = enemy_strength[eid]
			weakest_id = eid
	return weakest_id


static func _avg_production(state: Dictionary) -> float:
	var owned: Array = state["owned_systems"]
	if owned.is_empty():
		return 0.0
	var total: float = 0.0
	for sys in owned:
		total += sys.production_rate
	return total / owned.size()


static func _all_upgraded(state: Dictionary) -> bool:
	for sys in state["owned_systems"]:
		if sys.production_rate < ShipTypes.MAX_PRODUCTION_RATE:
			return false
	return true


static func _total_fighters(state: Dictionary) -> int:
	var total: int = 0
	for sys in state["owned_systems"]:
		total += sys.fighter_count
	return total


static func _total_bombers(state: Dictionary) -> int:
	var total: int = 0
	for sys in state["owned_systems"]:
		total += sys.bomber_count
	return total


static func _build_fleet_order(source: StarSystem, target_id: int,
							   fighter_fraction: float, bomber_fraction: float = 0.0,
							   min_garrison: int = 4,
							   recently_attacked: Dictionary = {}) -> Dictionary:
	# F1: systems that were recently attacked hold an extra safety buffer
	var eff_garrison: int = min_garrison + (4 if recently_attacked.has(source.system_id) else 0)
	var available_fighters: int = max(0, source.fighter_count - eff_garrison)
	var send_fighters: int = int(available_fighters * fighter_fraction)
	var send_bombers: int = int(source.bomber_count * bomber_fraction)
	if send_fighters <= 0 and send_bombers <= 0:
		return {}
	return {
		"source_id": source.system_id,
		"target_id": target_id,
		"fighters": send_fighters,
		"bombers": send_bombers,
	}


## Returns true if we have enough available fighters to overpower the target.
static func _can_overpower(available_fighters: int, target: Dictionary, ratio: float = 1.5) -> bool:
	return available_fighters >= _estimate_strength(target) * ratio


## Returns true if the fighters this system would send (fraction × surplus above garrison)
## are enough to beat a neutral target including the defender bonus.
static func _neutral_is_attackable(sys: StarSystem, target: Dictionary, fraction: float, garrison: int) -> bool:
	var avail: int = int((sys.fighter_count - garrison) * fraction)
	return _can_overpower(avail, target, Combat.DEFENDER_BONUS)


## P3: like _can_overpower but multiplies required strength by a factor based on how many
## times we have previously failed attacking this target (failed_attacks TTL dict).
## Each failed attempt adds 50% more required strength, capped at 3× total boost.
static func _can_overpower_adj(available: int, target: Dictionary, ratio: float, failed_attacks: Dictionary) -> bool:
	var fail_count: int = failed_attacks.get(target.get("system_id", -1), 0)
	var boost: float = 1.0 + 0.5 * minf(fail_count, 4)
	return float(available) >= _estimate_strength(target) * ratio * boost


## C1: Counter-attack depleted enemy systems immediately after successful defense.
## Called when recently_attacked is not empty. Targets enemy systems that sent a fleet
## this turn (depleted_systems) — they are weak right now. Ratio 1.0 (no inflation).
static func _add_counter_attack_orders(state: Dictionary, fleet_orders: Array, garrison: int) -> void:
	var depleted: Dictionary = state.get("depleted_systems", {})
	if depleted.is_empty():
		return
	var enemies: Array = _get_known_enemies(state)
	var failed: Dictionary = state.get("failed_attacks", {})
	for sys in state["owned_systems"]:
		if sys.fighter_count <= garrison:
			continue
		if _has_fleet_targeting_from(state, sys.system_id):
			continue
		for known in enemies:
			if not depleted.has(known["system_id"]):
				continue
			if sys.position.distance_to(known["position"]) > UniverseGenerator.MAX_SYSTEM_DISTANCE:
				continue
			# Attack at ratio 1.0 — enemy just sent their fleet out
			if not _can_overpower_adj(sys.fighter_count - garrison, known, 1.0, failed):
				continue
			var order: Dictionary = _build_fleet_order(sys, known["system_id"], 0.8, 0.0, garrison)
			if not order.is_empty():
				fleet_orders.append(order)
				break


## Forward surplus troops from interior (non-frontier) systems to frontier systems.
## D2: in defensive_mode garrison is raised by 3; recently_attacked systems are skipped as source.
static func _add_interior_forwarding(state: Dictionary, fleet_orders: Array, garrison: int = 6, prod_scale: bool = false) -> void:
	var def_bonus: int = 3 if state.get("defensive_mode", false) else 0
	var recently_atk: Dictionary = state.get("recently_attacked", {})
	var frontier: Array = []
	for s in state["owned_systems"]:
		if _is_frontier(s, state):
			frontier.append(s)
	if frontier.is_empty():
		return
	for sys in state["owned_systems"]:
		if _is_frontier(sys, state):
			continue
		if recently_atk.has(sys.system_id):
			continue  # D2: don't strip troops from systems that were recently hit
		var eff_garrison: int = max(4, garrison + def_bonus + (sys.production_rate if prod_scale else 0))
		if sys.fighter_count <= eff_garrison + 2:
			continue
		if _has_fleet_targeting_from(state, sys.system_id):
			continue
		var best_target: StarSystem = null
		var best_dist: float = INF
		for fs in frontier:
			var d: float = sys.position.distance_to(fs.position)
			if d < best_dist:
				best_dist = d
				best_target = fs
		if best_target == null:
			continue
		var order: Dictionary = _build_fleet_order(sys, best_target.system_id, 0.6, 0.0, eff_garrison)
		if not order.is_empty():
			fleet_orders.append(order)


## Score-based expansion: prefer high-production neutrals over nearest ones.
## C1: bonus for systems we've already bombed (weaker, easier to take).
## C2: penalty for contested systems (frequently change hands).
## I3: shield cost applied as distance multiplier to avoid costly-to-reach targets.
## K1: when avoid_enemy_dir=true, penalise targets whose direction from source aligns
##     with a known enemy system — keeps expansion in safe corridors away from the front.
static func _find_best_expansion_target(source_pos: Vector2, candidates: Array, state: Dictionary, avoid_enemy_dir: bool = false) -> Dictionary:
	var best: Dictionary = {}
	var best_score: float = -INF
	var prod_damage: Dictionary = state.get("cumulative_prod_damage", {})
	var contested: Dictionary = state.get("contested_systems", {})
	# K1: pre-build list of unit vectors toward known enemy systems
	var enemy_dirs: Array = []
	if avoid_enemy_dir:
		for k in state["known_systems"]:
			if k["owner_id"] >= 0 and k["owner_id"] != state["player_id"]:
				var d: Vector2 = k["position"] - source_pos
				if d.length_squared() > 0.0:
					enemy_dirs.append(d.normalized())
	for c in candidates:
		var sid: int = c["system_id"] if c is Dictionary else c.system_id
		if _has_fleet_targeting(state, sid):
			continue
		var pos: Vector2 = c["position"] if c is Dictionary else c.position
		var dist: float = source_pos.distance_to(pos)
		if dist <= 0.0:
			dist = 1.0
		var prod: float = c.get("production_rate", 3) if c is Dictionary else c.production_rate
		# I3: multiply effective distance by shield cost (crossing enemy shields = harder to reach)
		var shield_cost: float = _ai_path_shield_cost(state, source_pos, pos)
		var score: float = prod * 100.0 / (dist * shield_cost)
		# C1: bonus for systems we've bombed into weakness
		if prod_damage.has(sid):
			score *= 1.0 + minf(float(prod_damage[sid]) * 0.1, 0.5)
		# FUT-35: contested bounty targets get an expansion bonus; exempt from C2 penalty
		# (frequent ownership changes are expected and indicate the bounty is active)
		if state.get("contested_ids", []).has(sid):
			score *= 2.0
		# C2: penalty for non-FUT-35 systems that frequently change hands (risky to hold)
		elif contested.has(sid):
			score *= maxf(1.0 - float(contested[sid]) * 0.2, 0.3)
		# K1: penalty when target lies in the same direction as a known enemy
		if not enemy_dirs.is_empty():
			var dir_to_target: Vector2 = (pos - source_pos).normalized()
			var max_alignment: float = 0.0
			for edir in enemy_dirs:
				var a: float = dir_to_target.dot(edir)
				if a > max_alignment:
					max_alignment = a
			# alignment 0→1: no penalty → up to −60% at perfect alignment
			score *= maxf(0.4, 1.0 - max_alignment * 0.6)
		if score > best_score:
			best_score = score
			best = c
	return best


## Returns true when RUSH player owns > 60 % of all visible systems.
static func _rush_is_dominant(state: Dictionary) -> bool:
	var total_visible: int = state["owned_systems"].size() + state["known_systems"].size()
	if total_visible == 0:
		return false
	return float(state["owned_systems"].size()) / float(total_visible) > 0.6


## Reinforce all threatened frontier systems (enemy strength > own garrison), sorted by
## threat ratio. Each threatened system gets one reinforcement from the nearest interior system.
## FoW delta: depleted enemy systems count as partial threat (fleet may be en route).
## A3: recently attacked systems always appear as threatened (minimum ratio 1.5).
static func _add_threat_response(state: Dictionary, fleet_orders: Array, garrison: int, prod_scale: bool = false) -> void:
	var depleted: Dictionary = state.get("depleted_systems", {})
	var recently_attacked: Dictionary = state.get("recently_attacked", {})
	var buildup_w: Dictionary = state.get("buildup_warnings", {})
	var threats: Array = []
	for sys in state["owned_systems"]:
		var is_recently_attacked: bool = recently_attacked.has(sys.system_id)
		if not _is_frontier(sys, state) and not is_recently_attacked:
			continue
		var threat: float = 0.0
		for known in state["known_systems"]:
			if known["owner_id"] < 0 or known["owner_id"] == state["player_id"]:
				continue
			if sys.position.distance_to(known["position"]) <= UniverseGenerator.MAX_SYSTEM_DISTANCE * 1.5:
				# Depleted systems: add departed fleet as additional threat (0.7 weight)
				if depleted.has(known["system_id"]):
					var dep: Dictionary = depleted[known["system_id"]]
					threat += float(dep.get("departed", 0)) * 0.7
				else:
					var base_threat: float = _estimate_strength(known)
					# B1: amplify threat when enemy is rapidly building up forces nearby
					if buildup_w.has(known["system_id"]):
						base_threat += float(buildup_w[known["system_id"]]) * 0.5
					threat += base_threat
		var ratio: float = threat / max(1.0, float(sys.fighter_count))
		if is_recently_attacked:
			ratio = maxf(ratio, 1.5)  # A3: force inclusion with minimum urgency
		# V2: pre-emptive — nearby enemy just sent a fleet; boost ratio even if not yet attacked
		if ratio <= 1.0:
			for known in state["known_systems"]:
				if known["owner_id"] < 0 or known["owner_id"] == state["player_id"]:
					continue
				if depleted.has(known["system_id"]) and \
						sys.position.distance_to(known["position"]) <= UniverseGenerator.MAX_SYSTEM_DISTANCE:
					ratio = maxf(ratio, 1.2)
					break
		if ratio <= 1.0:
			continue
		threats.append({"sid": sys.system_id, "ratio": ratio})
	if threats.is_empty():
		return
	threats.sort_custom(func(a, b): return a["ratio"] > b["ratio"])
	for t in threats:
		var target_id: int = t["sid"]
		for sys in state["owned_systems"]:
			if sys.system_id == target_id:
				continue
			if _is_frontier(sys, state):
				continue
			var src_garrison: int = garrison + (sys.production_rate if prod_scale else 0)
			if sys.fighter_count <= src_garrison + 2:
				continue
			if _has_fleet_targeting_from(state, sys.system_id):
				continue
			var order: Dictionary = _build_fleet_order(sys, target_id, 0.6, 0.0, src_garrison)
			if not order.is_empty():
				fleet_orders.append(order)
				break


## Coordinated attack: pick the globally best enemy target by production/strength ratio,
## then send from all qualifying nearby systems. Only commits if combined force >= threshold × target.
## Persistent attack_target_id is preferred; depleted targets need only 1.0× force (vs 1.5× normal).
## B2: enters buildup mode when close to threshold; forces attack after 3 buildup turns.
## Returns the chosen target system_id, or -1 if no attack was launched (buildup = -1 too).
static func _add_coordinated_attack(state: Dictionary, fleet_orders: Array,
								   enemies: Array, garrison: int, fraction: float,
								   max_range_mult: float = 2.5, bomber_fraction: float = 0.0) -> int:
	if enemies.is_empty():
		# Clear buildup state when no enemies visible
		state["new_ai_state"]["buildup_mode"] = false
		state["new_ai_state"]["buildup_target_id"] = -1
		state["new_ai_state"]["buildup_since"] = 0
		return -1
	var persistent_target: int = state.get("attack_target_id", -1)
	var depleted: Dictionary = state.get("depleted_systems", {})
	var damaged: Dictionary = state.get("damaged_systems", {})
	var failed: Dictionary = state.get("failed_attacks", {})
	var reconquest: Dictionary = state.get("reconquest_targets", {})
	var b_mode: bool = state.get("buildup_mode", false)
	var b_target: int = state.get("buildup_target_id", -1)
	var b_since: int = state.get("buildup_since", 0)

	# Prefer persistent target if it's in the candidate list and not a failed attack
	var best_target: Dictionary = {}
	if persistent_target >= 0 and not failed.has(persistent_target):
		for t in enemies:
			if t["system_id"] == persistent_target:
				best_target = t
				break

	# Score-based fallback: discount depleted, boost damaged/reconquest, skip failed
	var dominant_enemy: int = state.get("dominant_enemy_id", -1)
	var enemy_rings: Dictionary = state.get("enemy_ring_systems", {})
	if best_target.is_empty():
		var best_score: float = -INF
		for t in enemies:
			var tid: int = t["system_id"]
			if failed.has(tid):
				continue  # A2: skip targets where we recently failed
			var str_est: float = _estimate_strength(t)
			if depleted.has(tid):
				str_est *= depleted[tid].get("ratio", 1.0)
				str_est = max(1.0, str_est)
			var score: float = t.get("production_rate", 3) / str_est
			if damaged.has(tid):
				score *= 1.5  # A1: boost damaged targets for follow-up
			if reconquest.has(tid):
				score *= 2.0  # D3: highest priority — take back our lost territory
			if dominant_enemy >= 0 and t.get("owner_id", -1) == dominant_enemy:
				score *= 1.3  # H2: pressure dominant enemies — accelerates their rebellions
			if enemy_rings.has(tid):
				score *= 0.7  # I3: ring-protected systems are harder to hold after conquest
			# FUT-35: contested systems are high-priority targets (bounty reward);
			# escalate further within the advance-notice window before rotation
			if state.get("contested_ids", []).has(tid):
				var _rot: int = state.get("next_contested_rotation_turn", 0)
				var _turn: int = state.get("current_turn", 0)
				var _near_rot: bool = _rot > 0 and (_rot - _turn) <= ShipTypes.CONTESTED_ADVANCE_NOTICE_TURNS
				score *= ShipTypes.AI_CONTESTED_ROTATION_BOOST if _near_rot else 2.0
			# Rush avoids heavily-fortified targets — batteries bleed attacking forces and
			# negate Rush's numbers advantage; better to cherry-pick soft targets instead.
			# Apply penalty even when battery count is unknown but presence is confirmed
			# (FoW: count=-1 but has_batteries=true means the system was seen with batteries).
			if state.get("tactic", -1) == Player.AiTactic.RUSH:
				var bat_count: int = t.get("battery_count", -1)
				if bat_count >= ShipTypes.RUSH_AVOID_BATTERY_THRESHOLD:
					score *= ShipTypes.RUSH_BATTERY_SCORE_PENALTY
				elif bat_count < 0 and t.get("has_batteries", false):
					score *= ShipTypes.RUSH_BATTERY_UNKNOWN_PENALTY
			if score > best_score:
				best_score = score
				best_target = t

	if best_target.is_empty():
		return -1

	var target_id: int = best_target["system_id"]
	var is_depleted: bool = depleted.has(target_id)
	var is_damaged: bool = damaged.has(target_id)
	var is_reconquest: bool = reconquest.has(target_id)
	var _base_ratio: float
	var _ratio_tactic: int = state.get("tactic", Player.AiTactic.BALANCED)
	if _ratio_tactic == Player.AiTactic.RUSH:
		_base_ratio = ShipTypes.AI_RATIO_RUSH
	elif _ratio_tactic == Player.AiTactic.FORTRESS:
		_base_ratio = ShipTypes.AI_RATIO_FORTRESS
	elif _ratio_tactic == Player.AiTactic.ECONOMY:
		_base_ratio = ShipTypes.AI_RATIO_ECONOMY
	elif _ratio_tactic == Player.AiTactic.BOMBER:
		_base_ratio = ShipTypes.AI_RATIO_BOMBER
	else:
		_base_ratio = ShipTypes.AI_RATIO_BALANCED
	var required_ratio: float = 1.0 if is_depleted else _base_ratio
	if is_damaged:
		required_ratio -= 0.3  # A1: easier to commit when we already hurt them
	if is_reconquest:
		required_ratio -= 0.2  # D3: lower bar to reclaim our own systems
	required_ratio = maxf(required_ratio, 0.8)
	required_ratio += state.get("force_ratio_modifier", 0.0)

	# B2: after 3 rounds of buildup for this exact target, lower threshold and force attack
	var in_buildup_here: bool = b_mode and b_target == target_id
	if in_buildup_here and b_since >= 3:
		required_ratio = maxf(required_ratio - 0.4, 0.6)

	var tpos: Vector2 = best_target["position"]
	var max_range: float = UniverseGenerator.MAX_SYSTEM_DISTANCE * max_range_mult
	var contributors: Array = []
	var total_available: int = 0
	for sys in state["owned_systems"]:
		if _has_fleet_targeting_from(state, sys.system_id):
			continue
		if sys.position.distance_to(tpos) > max_range:
			continue
		var avail: int = sys.fighter_count - garrison
		if avail <= 0:
			continue
		total_available += avail
		contributors.append(sys)

	if not _can_overpower(total_available, best_target, required_ratio):
		# B2: if we have ≥70% of required force, enter/continue buildup mode
		if _can_overpower(total_available, best_target, required_ratio * 0.7):
			state["new_ai_state"]["buildup_mode"] = true
			state["new_ai_state"]["buildup_target_id"] = target_id
			state["new_ai_state"]["buildup_since"] = (b_since + 1) if in_buildup_here else 0
		elif b_target == target_id:
			# Too weak — abandon this buildup target
			state["new_ai_state"]["buildup_mode"] = false
			state["new_ai_state"]["buildup_target_id"] = -1
			state["new_ai_state"]["buildup_since"] = 0
		return -1

	# Ratio met: attack and clear buildup state
	state["new_ai_state"]["buildup_mode"] = false
	state["new_ai_state"]["buildup_target_id"] = -1
	state["new_ai_state"]["buildup_since"] = 0

	# Don't reschedule if this target already has pending staggered orders
	for att in state["new_ai_state"].get("scheduled_attacks", []):
		if att.get("target_id", -1) == target_id:
			return target_id  # attack already in progress

	# Build orders; stagger departures so all fleets arrive at the same turn
	var ra: Dictionary = state.get("recently_attacked", {})
	var cur_turn: int = state.get("current_turn", 0)
	# First pass: calculate max travel time across all contributors
	var max_tt: int = 0
	for sys in contributors:
		var order: Dictionary = _build_fleet_order(sys, target_id, fraction, bomber_fraction, garrison, ra)
		if order.is_empty():
			continue
		var dist: float = sys.position.distance_to(tpos)
		var tt: int = Fleet.calculate_travel_time(dist, max(1, order["fighters"]), order.get("bombers", 0))
		if tt > max_tt:
			max_tt = tt
	# Second pass: send immediately or schedule for later
	for sys in contributors:
		var order: Dictionary = _build_fleet_order(sys, target_id, fraction, bomber_fraction, garrison, ra)
		if order.is_empty():
			continue
		var dist: float = sys.position.distance_to(tpos)
		var tt: int = Fleet.calculate_travel_time(dist, max(1, order["fighters"]), order.get("bombers", 0))
		var offset: int = max_tt - tt
		if offset == 0:
			fleet_orders.append(order)
		else:
			order["departure_turn"] = cur_turn + offset
			state["new_ai_state"]["scheduled_attacks"].append(order)
	return target_id


## B3: opportunistic secondary attacks from frontier systems that are heavily overstaffed
## relative to a nearby enemy belonging to a different player than the primary target owner.
## Requires ≥2× estimated strength available above garrison.
static func _add_opportunistic_attacks(state: Dictionary, fleet_orders: Array,
									   primary_owner: int, garrison: int) -> void:
	if primary_owner < 0:
		return
	var enemies: Array = _get_known_enemies(state)
	var secondary: Array = enemies.filter(func(e): return e["owner_id"] != primary_owner)
	if secondary.is_empty():
		return
	for sys in state["owned_systems"]:
		if not _is_frontier(sys, state):
			continue
		if _has_fleet_targeting_from(state, sys.system_id):
			continue
		# Only systems facing the secondary enemy (not the primary front)
		var nearby_sec: Array = secondary.filter(func(e):
			return sys.position.distance_to(e["position"]) <= UniverseGenerator.MAX_SYSTEM_DISTANCE * 1.5)
		if nearby_sec.is_empty():
			continue
		var target: Dictionary = _find_nearest_untargeted(sys.position, nearby_sec, state)
		if target.is_empty():
			continue
		var avail: int = sys.fighter_count - garrison
		if avail <= 0:
			continue
		# Only attack if clearly stronger — don't weaken the front
		if avail < _estimate_strength(target) * 1.3:
			continue
		var order: Dictionary = _build_fleet_order(sys, target["system_id"], 0.5, 0.0, garrison)
		if not order.is_empty():
			fleet_orders.append(order)


## FUT-31: Send one non-cyclic scouting patrol from a rear system toward the
## highest-priority unknown region. Waypoint = midpoint between source and target;
## fighters return home after one round trip (cyclic=false, no fighter lost).
## F5: score unknowns by proximity to known enemy systems.
static func _add_scouting_orders(state: Dictionary, patrol_orders: Array) -> void:
	var known_ids: Dictionary = {}
	for k in state["known_systems"]:
		known_ids[k["system_id"]] = true
	for sys in state["owned_systems"]:
		known_ids[sys.system_id] = true
	var unknown: Array = []
	for sys in state["all_systems"]:
		if not known_ids.has(sys.system_id):
			# D4: skip if a fleet or patrol already covers this area
			if not _has_fleet_targeting(state, sys.system_id) and \
					not _has_patrol_near(state, sys.position, 80.0):
				unknown.append(sys)
	if unknown.is_empty():
		return
	# F5: build enemy position list for proximity scoring
	var enemy_positions: Array = []
	for k in state["known_systems"]:
		if k["owner_id"] >= 0 and k["owner_id"] != state["player_id"]:
			enemy_positions.append(k["position"])
	for sys in state["owned_systems"]:
		if _is_frontier(sys, state):
			continue
		if sys.fighter_count < 6:  # lower threshold: patrol returns fighters
			continue
		if _has_fleet_targeting_from(state, sys.system_id):
			continue
		# Skip if this system already has a patrol originating from it
		var has_patrol: bool = false
		for fleet in state["my_fleets"]:
			if fleet.is_patrol and fleet.source_system_id == sys.system_id:
				has_patrol = true
				break
		if has_patrol:
			continue
		var best: StarSystem = null
		var best_score: float = -INF
		for u in unknown:
			var d: float = sys.position.distance_to(u.position)
			var score: float = 1.0 / (d + 1.0)
			for epos in enemy_positions:
				var ed: float = u.position.distance_to(epos)
				score += 0.5 / (ed + 1.0)
			if score > best_score:
				best_score = score
				best = u
		if best == null:
			continue
		# Waypoint: the unknown system itself — patrol corridor must reach it
		# so sensor range covers the target and reveals fighter count.
		var waypoint: Vector2 = best.position
		patrol_orders.append({
			"source_id": sys.system_id,
			"waypoint": waypoint,
			"fighters": 3,
			"bombers": 0,
			"cyclic": false,
		})
		return


static func _find_nearest_untargeted(source_pos: Vector2, candidates: Array, state: Dictionary) -> Dictionary:
	var best: Dictionary = {}
	var best_dist: float = INF
	for c in candidates:
		var sid: int = c["system_id"] if c is Dictionary else c.system_id
		if _has_fleet_targeting(state, sid):
			continue
		var pos: Vector2 = c["position"] if c is Dictionary else c.position
		var dist: float = source_pos.distance_to(pos)
		if dist < best_dist:
			best_dist = dist
			best = c
	return best


## Like _find_nearest_untargeted but penalizes targets behind enemy shield lines.
static func _find_nearest_untargeted_shield_aware(source_pos: Vector2, candidates: Array, state: Dictionary) -> Dictionary:
	var best: Dictionary = {}
	var best_score: float = INF
	for c in candidates:
		var sid: int = c["system_id"] if c is Dictionary else c.system_id
		if _has_fleet_targeting(state, sid):
			continue
		var pos: Vector2 = c["position"] if c is Dictionary else c.position
		var dist: float = source_pos.distance_to(pos)
		var shield_cost = _ai_path_shield_cost(state, source_pos, pos)
		var score: float = dist * shield_cost
		if score < best_score:
			best_score = score
			best = c
	return best


# ── Common early expansion phase ─────────────────────────────────

static func _should_early_expand(state: Dictionary) -> bool:
	var neutrals: Array = _get_known_neutrals(state)
	var enemies: Array = _get_known_enemies(state)
	# Early expansion: no enemies known, or far more neutrals than enemies (frontier not yet met)
	return neutrals.size() > 0 and (enemies.size() == 0 or enemies.size() * 3 < neutrals.size())


static func _execute_early_expansion(state: Dictionary) -> Dictionary:
	var production_changes: Array = []
	var fleet_orders: Array = []

	for sys in state["owned_systems"]:
		if sys.production_mode != StarSystem.ProductionMode.FIGHTERS:
			production_changes.append({"system_id": sys.system_id, "mode": StarSystem.ProductionMode.FIGHTERS})

	# No enemies yet — all tactics expand aggressively with minimal reserve
	var neutrals: Array = _get_known_neutrals(state)
	for sys in state["owned_systems"]:
		if sys.fighter_count <= 2:
			continue
		# K1: avoid expanding toward known enemies for non-RUSH tactics
		var avoid_dir: bool = state["tactic"] != Player.AiTactic.RUSH
		var target: Dictionary = _find_best_expansion_target(sys.position, neutrals, state, avoid_dir)
		if target.is_empty() or not _neutral_is_attackable(sys, target, 0.8, 2):
			continue
		var order: Dictionary = _build_fleet_order(sys, target["system_id"], 0.8, 0.0, 2)
		if not order.is_empty():
			fleet_orders.append(order)

	return {"production_changes": production_changes, "fleet_orders": fleet_orders}


# ── Tactic implementations ───────────────────────────────────────

## H5: Consolidation mode — triggered when dominance ≥ rebellion threshold or
## rebellion_pressure ≥ 3.  Fortress is excluded (always well-built).
## Behaviour is tactic-specific:
##   Balanced — full consolidation: battery cap 5, garrison 12, attack only at 3:1
##   Economy  — secure valuable stars: battery cap 4 on high-prod systems, garrison 8, attack at 2:1
##   Rush     — light consolidation: battery cap 2 on large systems only, garrison 4, attack at 1.5:1
static func _execute_consolidation(state: Dictionary) -> Dictionary:
	var production_changes: Array = []
	var fleet_orders: Array = []
	var tactic: int = state["tactic"]

	# Tactic-specific parameters
	var garrison: int
	var battery_cap: int
	var attack_threshold: float
	var min_prod_for_battery: int  # minimum production_rate to warrant a battery
	if tactic == Player.AiTactic.RUSH:
		garrison = 10
		battery_cap = 2
		attack_threshold = 2.0
		min_prod_for_battery = 3  # only large systems
	elif tactic == Player.AiTactic.ECONOMY:
		garrison = 8
		battery_cap = 4
		attack_threshold = 2.0
		min_prod_for_battery = 3  # Economy's valuable high-production stars
	else:  # BALANCED (and any other tactic)
		garrison = 12
		battery_cap = 2
		attack_threshold = 3.0
		min_prod_for_battery = 2

	for sys in state["owned_systems"]:
		if sys.is_rebel:
			continue
		# Batteries only on enemy-adjacent systems (not all systems)
		var can_build_battery: bool = sys.battery_count < battery_cap \
			and sys.production_rate >= min_prod_for_battery \
			and _is_enemy_frontier(sys, state)
		if can_build_battery:
			if sys.production_mode != StarSystem.ProductionMode.BATTERY_BUILD:
				production_changes.append({"system_id": sys.system_id, "mode": StarSystem.ProductionMode.BATTERY_BUILD})
		elif sys.production_rate < ShipTypes.MAX_PRODUCTION_RATE:
			if sys.production_mode != StarSystem.ProductionMode.UPGRADE:
				production_changes.append({"system_id": sys.system_id, "mode": StarSystem.ProductionMode.UPGRADE})
		elif sys.production_mode != StarSystem.ProductionMode.FIGHTERS:
			production_changes.append({"system_id": sys.system_id, "mode": StarSystem.ProductionMode.FIGHTERS})

	_add_threat_response(state, fleet_orders, garrison, true)

	var enemies: Array = _get_known_enemies(state)
	var ra: Dictionary = state.get("recently_attacked", {})
	var fa: Dictionary = state.get("failed_attacks", {})
	for sys in state["owned_systems"]:
		var sys_garrison: int = garrison + sys.production_rate
		if sys.fighter_count <= sys_garrison:
			continue
		if _has_fleet_targeting_from(state, sys.system_id):
			continue
		var target: Dictionary = _find_nearest_untargeted(sys.position, enemies, state)
		# P6: skip targets we have repeatedly failed to take
		if not target.is_empty() and fa.get(target["system_id"], 0) >= 2:
			continue
		if not target.is_empty() and _can_overpower_adj(sys.fighter_count - sys_garrison, target, attack_threshold, fa):
			var order: Dictionary = _build_fleet_order(sys, target["system_id"], 0.6, 0.0, sys_garrison, ra)
			if not order.is_empty():
				fleet_orders.append(order)

	_add_interior_forwarding(state, fleet_orders, garrison, true)
	return {"production_changes": production_changes, "fleet_orders": fleet_orders}


static func _execute_rush(state: Dictionary) -> Dictionary:
	var production_changes: Array = []
	var fleet_orders: Array = []

	# H4: when close to rebellion threshold, build one battery on a large system
	var rush_h4_sid: int = -1
	if state.get("own_dominance", -1.0) >= 1.2:
		for sys in state["owned_systems"]:
			if sys.battery_count < 1 and sys.production_rate >= 3 and not sys.is_rebel:
				production_changes.append({"system_id": sys.system_id, "mode": StarSystem.ProductionMode.BATTERY_BUILD})
				rush_h4_sid = sys.system_id
				break

	for sys in state["owned_systems"]:
		if sys.system_id == rush_h4_sid:
			continue  # Let H4 system build its battery
		if sys.production_mode != StarSystem.ProductionMode.FIGHTERS:
			production_changes.append({"system_id": sys.system_id, "mode": StarSystem.ProductionMode.FIGHTERS})

	var neutrals: Array = _get_known_neutrals(state)
	var enemies: Array = _get_known_enemies(state)
	var weakest: int = _weakest_enemy_player(state)

	# Coordinated attack on enemies FIRST — enemy pressure takes priority over expansion
	var main_owner: int = -1
	if enemies.size() > 0:
		var attack_targets: Array = enemies
		var nemesis: int = state.get("nemesis_id", -1)
		if nemesis >= 0:
			var nm: Array = enemies.filter(func(e): return e["owner_id"] == nemesis)
			if not nm.is_empty():
				attack_targets = nm
				main_owner = nemesis
		elif weakest >= 0:
			var weak: Array = enemies.filter(func(e): return e["owner_id"] == weakest)
			if not weak.is_empty():
				attack_targets = weak
				main_owner = weakest
		if main_owner < 0 and not attack_targets.is_empty():
			main_owner = attack_targets[0]["owner_id"]
		var chosen_tid: int = _add_coordinated_attack(state, fleet_orders, attack_targets, 2, 0.75)
		state["new_ai_state"]["attack_target_id"] = chosen_tid
		if chosen_tid < 0 or chosen_tid != state.get("attack_target_id", -1):
			state["new_ai_state"]["attack_target_age"] = 0

	# B3: opportunistic secondary attacks on a different front
	_add_opportunistic_attacks(state, fleet_orders, main_owner, 2)

	# Neutral expansion with systems not committed to enemy attacks.
	# Garrison 4 (was 2): keeps a minimum combat reserve so newly-taken neutrals
	# aren't immediately retaken; slows early snowball slightly.
	for sys in state["owned_systems"]:
		if sys.fighter_count <= 6:
			continue
		if _has_fleet_targeting_from(state, sys.system_id):
			continue
		if neutrals.size() > 0:
			var target: Dictionary = _find_best_expansion_target(sys.position, neutrals, state)
			if target.is_empty() or not _neutral_is_attackable(sys, target, 0.75, 4):
				continue
			var order: Dictionary = _build_fleet_order(sys, target["system_id"], 0.75, 0.0, 4)
			if not order.is_empty():
				fleet_orders.append(order)
	# E2: minimal threat response when recently attacked (garrison=2 preserves RUSH aggression)
	if state.get("recently_attacked", {}).size() > 0:
		_add_threat_response(state, fleet_orders, 2)
	_add_interior_forwarding(state, fleet_orders, 2)
	return {"production_changes": production_changes, "fleet_orders": fleet_orders}


## Find the best battery-rich enemy target for a bomber strike.
## Returns a known-system dict (with system_id, position, battery_count) or empty dict.
static func _find_battery_rich_target(state: Dictionary, enemies: Array) -> Dictionary:
	var best: Dictionary = {}
	var best_bat: int = BOMBER_STRIKE_MIN_TARGET_BATTERIES - 1
	for e in enemies:
		var bat: int = e.get("battery_count", -1)
		if bat > best_bat:
			best_bat = bat
			best = e
	return best


## Send a bomber strike: all bombers from the nearest system that has bombers, plus
## a fighter escort sized to absorb battery fire so bombers reach ship-to-ship combat intact.
## escort_min is the minimum escort regardless of battery count.
## Returns true if an order was added.
static func _add_bomber_strike(state: Dictionary, fleet_orders: Array,
							   target_id: int, escort_min: int = 3) -> bool:
	# Look up target position and battery count from known systems
	var target_pos: Vector2 = Vector2.ZERO
	var target_bat: int = 0
	for known in state["known_systems"]:
		if known["system_id"] == target_id:
			target_pos = known["position"]
			var bat: int = known.get("battery_count", -1)
			if bat >= 0:
				target_bat = bat
			elif known.get("has_batteries", false):
				target_bat = 3  # conservative estimate when count unknown
			break
	if target_pos == Vector2.ZERO:
		return false

	# Escort must absorb full battery volley so bombers pass through unharmed
	# Batteries deal BATTERY_DAMAGE_PER_ROUND per battery at full effectiveness vs fighters
	var bat_absorb: int = ceili(target_bat * ShipTypes.BATTERY_DAMAGE_PER_ROUND)
	var desired_escort: int = maxi(escort_min, bat_absorb)

	var best_sys: StarSystem = null
	var best_score: float = -1.0
	for sys in state["owned_systems"]:
		if sys.bomber_count <= 0:
			continue
		if _has_fleet_targeting_from(state, sys.system_id):
			continue
		var dist: float = sys.position.distance_to(target_pos)
		var score: float = float(sys.bomber_count) / (dist + 1.0)
		if score > best_score:
			best_score = score
			best_sys = sys
	if best_sys == null:
		return false

	var send_bombers: int = best_sys.bomber_count
	if send_bombers <= 0:
		return false
	# Require enough fighters to send full escort AND keep a defensive garrison.
	# Garrison must be at least escort_min or 8, whichever is larger.
	var garrison: int = maxi(escort_min, 8)
	if best_sys.fighter_count < desired_escort + garrison:
		return false  # not enough fighters — don't strip the garrison
	var send_fighters: int = desired_escort
	fleet_orders.append({
		"source_id": best_sys.system_id,
		"target_id": target_id,
		"fighters": send_fighters,
		"bombers": send_bombers,
	})
	return true


static func _execute_fortress(state: Dictionary) -> Dictionary:
	var production_changes: Array = []
	var fleet_orders: Array = []

	# Fortress: try to activate shields on frontier systems with >= 2 batteries
	var shield_partner = _find_fortress_shield_partner(state)

	# G1: build bombers when fighters exceed garrison needs and not in buildup.
	# Surplus = fighters > owned_systems × 12; target ~33% bomber ratio.
	# Computed before the loop so the main loop can protect the bomber system.
	var g1_active: bool = state["owned_systems"].size() >= 5 \
		and _total_fighters(state) > state["owned_systems"].size() * 12 \
		and not state.get("buildup_mode", false) \
		and _total_bombers(state) * 2 < _total_fighters(state)
	var g1_assigned: bool = false

	for sys in state["owned_systems"]:
		# Skip systems being used for shield activation
		if shield_partner.has("source") and sys.system_id == shield_partner["source"]:
			continue
		if shield_partner.has("target") and sys.system_id == shield_partner["target"]:
			continue
		var is_enemy_front: bool = _is_enemy_frontier(sys, state)
		if is_enemy_front:
			# FUT-41: frontier batteries capped at 2 (was 4) — enough to survive, not a production sink.
			if sys.battery_count < 2 and sys.production_mode != StarSystem.ProductionMode.BATTERY_BUILD:
				production_changes.append({"system_id": sys.system_id, "mode": StarSystem.ProductionMode.BATTERY_BUILD})
			elif sys.battery_count >= 2 and sys.production_mode != StarSystem.ProductionMode.FIGHTERS:
				production_changes.append({"system_id": sys.system_id, "mode": StarSystem.ProductionMode.FIGHTERS})
		elif _is_frontier(sys, state):
			# FUT-41 (defensive economy): a neutral-adjacent frontier system builds fighters to expand.
			if sys.production_mode != StarSystem.ProductionMode.FIGHTERS:
				production_changes.append({"system_id": sys.system_id, "mode": StarSystem.ProductionMode.FIGHTERS})
		else:
			# FUT-41 (defensive economy): deep interior — upgrade for economy from the start (like ECONOMY),
			# no wasted interior batteries. Simultaneous economy + frontier expansion beats pure turtling.
			if sys.production_rate < ShipTypes.MAX_PRODUCTION_RATE and sys.production_mode != StarSystem.ProductionMode.UPGRADE:
				production_changes.append({"system_id": sys.system_id, "mode": StarSystem.ProductionMode.UPGRADE})
			elif sys.production_rate >= ShipTypes.MAX_PRODUCTION_RATE:
				# G1: assign one hinterland MAX-prod system to bombers
				if g1_active and not g1_assigned and not _is_frontier(sys, state):
					if sys.production_mode != StarSystem.ProductionMode.BOMBERS:
						production_changes.append({"system_id": sys.system_id, "mode": StarSystem.ProductionMode.BOMBERS})
					g1_assigned = true
				elif sys.production_mode != StarSystem.ProductionMode.FIGHTERS:
					production_changes.append({"system_id": sys.system_id, "mode": StarSystem.ProductionMode.FIGHTERS})

	# Include shield_partner in production_changes if found
	if shield_partner.has("station_target"):
		production_changes.append({"system_id": shield_partner["source"], "shield_partner_station": shield_partner["station_target"]})
	elif shield_partner.has("source"):
		production_changes.append({"system_id": shield_partner["source"], "shield_partner": shield_partner["target"]})

	var neutrals: Array = _get_known_neutrals(state)
	var enemies: Array = _get_known_enemies(state)
	var max_dist: float = UniverseGenerator.MAX_SYSTEM_DISTANCE * 1.5

	# S1: stalemate pressure — separate defense garrison (stays high) from attack garrison
	# (reduces under stalemate to force offensive commitment).
	# Defense: 10-12 so Fortress stays survivable. Attack source: 6-10, drops when stalling.
	var _s_scale: float = state["new_ai_state"].get("stalemate_scale", 1.0)
	var fort_garrison: int = roundi(lerpf(10.0, 12.0, (_s_scale - 0.5) / 0.5))
	var fort_attack_garrison: int = roundi(lerpf(4.0, 7.0, (_s_scale - 0.5) / 0.5))  # FUT-41: commit more to attacks

	# Strike Package: send bomber precision-strike opportunistically; track for follow-up focus.
	# Fighter attacks are NOT suppressed — bombers operate in parallel.
	var cur_turn: int = state.get("current_turn", 0)
	var fort_strike_tid: int = state.get("bomber_strike_target_id", -1)
	var fort_strike_turn: int = state.get("bomber_strike_sent_turn", -1)
	var fort_strike_pending: bool = fort_strike_tid >= 0
	var fort_follow_up_ready: bool = fort_strike_pending \
		and (cur_turn - fort_strike_turn) >= BOMBER_STRIKE_FOLLOW_UP_DELAY
	# Propagate pending state until follow-up fires
	if fort_strike_pending and not fort_follow_up_ready:
		state["new_ai_state"]["bomber_strike_target_id"] = fort_strike_tid
		state["new_ai_state"]["bomber_strike_sent_turn"] = fort_strike_turn
	# Launch new strike if idle and bombers ready
	if not fort_strike_pending and _total_bombers(state) >= BOMBER_STRIKE_MIN_BOMBERS:
		var bt: Dictionary = _find_battery_rich_target(state, enemies)
		if not bt.is_empty():
			if _add_bomber_strike(state, fleet_orders, bt["system_id"], 3):
				state["new_ai_state"]["bomber_strike_target_id"] = bt["system_id"]
				state["new_ai_state"]["bomber_strike_sent_turn"] = cur_turn
				fort_strike_pending = true
				fort_strike_tid = bt["system_id"]

	# E1: threat response — reinforce frontier systems under attack
	_add_threat_response(state, fleet_orders, fort_garrison)

	# E3: coordinated attack — always fires; after follow-up delay, focus on the strike target
	if enemies.size() > 0:
		var attack_targets: Array = enemies
		if fort_follow_up_ready and fort_strike_tid >= 0:
			var focused: Array = enemies.filter(func(e): return e["system_id"] == fort_strike_tid)
			if not focused.is_empty():
				attack_targets = focused
		var chosen_tid: int = _add_coordinated_attack(state, fleet_orders, attack_targets, fort_attack_garrison, 0.5, 1.5 * _s_scale)
		state["new_ai_state"]["attack_target_id"] = chosen_tid
		if chosen_tid < 0 or chosen_tid != state.get("attack_target_id", -1):
			state["new_ai_state"]["attack_target_age"] = 0

	# D5: when fully fortified (≥2 own shield lines), become more aggressive
	var own_shield_count: int = 0
	for line in state["shield_lines"]:
		if line["owner_id"] == state["player_id"]:
			own_shield_count += 1
	var fortified: bool = own_shield_count >= 2
	# D2: under simultaneous attack, raise attack threshold further
	var attack_threshold: float = 1.5 if fortified else (2.5 if state.get("defensive_mode", false) else 1.6)  # FUT-41: press harder

	# D6: push mode — when we have clear fighter advantage, attack with reduced garrison
	var my_fighters: int = _total_fighters(state)
	var known_enemy_strength: float = 0.0
	for e in enemies:
		known_enemy_strength += _estimate_strength(e)
	var push_mode: bool = enemies.size() > 0 and known_enemy_strength > 0.0 \
		and my_fighters > known_enemy_strength * 1.25
	var push_garrison: int = 6 if push_mode else fort_garrison
	var push_threshold: float = 1.3 if push_mode else attack_threshold

	for sys in state["owned_systems"]:
		if sys.fighter_count <= 4:
			continue
		if _has_fleet_targeting_from(state, sys.system_id):
			continue
		# Priority expansion to high-value neutrals — K1: prefer safe corridors
		if neutrals.size() > 0:
			var target: Dictionary = _find_best_expansion_target(sys.position, neutrals, state, true)
			if not target.is_empty() and _neutral_is_attackable(sys, target, 0.6, 4):
				var order: Dictionary = _build_fleet_order(sys, target["system_id"], 0.6, 0.0, 4)
				if not order.is_empty():
					fleet_orders.append(order)
					continue
		# Enemies: cautious (fortress style), avoid shield crossings
		if sys.fighter_count <= push_garrison:
			continue
		for target in enemies:
			if _has_fleet_targeting(state, target["system_id"]):
				continue
			var dist: float = sys.position.distance_to(target["position"])
			if dist > max_dist:
				continue
			var shield_cost = _ai_path_shield_cost(state, sys.position, target["position"])
			if shield_cost > 2.0:
				continue  # Too costly to cross enemy shields
			if sys.fighter_count - push_garrison >= _estimate_strength(target) * push_threshold * shield_cost:
				var order: Dictionary = _build_fleet_order(sys, target["system_id"], 0.5, 1.0, push_garrison)
				if not order.is_empty():
					fleet_orders.append(order)
				break

	_add_interior_forwarding(state, fleet_orders, push_garrison)
	return {"production_changes": production_changes, "fleet_orders": fleet_orders}


## Find a valid shield partner for Fortress AI to activate a shield line.
## Returns {"source": id, "target": id} or empty dict.
static func _find_fortress_shield_partner(state: Dictionary) -> Dictionary:
	if not _ai_can_add_structure(state):
		return {}

	# Find frontier systems with >= 2 batteries that aren't already activating or maxed on lines
	var candidates: Array = []
	for sys in state["owned_systems"]:
		if not _is_frontier(sys, state):
			continue
		if sys.battery_count < ShipTypes.SHIELD_MIN_BATTERIES:
			continue
		if sys.production_mode == StarSystem.ProductionMode.SHIELD_ACTIVATE:
			continue
		if _count_ai_shield_lines(state, sys.system_id) >= ShipTypes.MAX_SHIELD_LINES_PER_SYSTEM:
			continue
		candidates.append(sys)

	# J2: ring-closing priority — prefer (A, C) pairs that complete a triangle via B
	var own_adj: Dictionary = {}
	for line in state["shield_lines"]:
		if line["owner_id"] != state["player_id"]:
			continue
		var la: int = line["system_a"]
		var lb: int = line["system_b"]
		if not own_adj.has(la): own_adj[la] = {}
		if not own_adj.has(lb): own_adj[lb] = {}
		own_adj[la][lb] = true
		own_adj[lb][la] = true
	for act in state["shield_activations"]:
		if act["owner_id"] != state["player_id"]:
			continue
		var aa: int = act["system_a"]
		var ab: int = act["system_b"]
		if not own_adj.has(aa): own_adj[aa] = {}
		if not own_adj.has(ab): own_adj[ab] = {}
		own_adj[aa][ab] = true
		own_adj[ab][aa] = true
	for source in candidates:
		var sa: int = source.system_id
		if not own_adj.has(sa):
			continue
		for b_id in own_adj[sa]:
			if not own_adj.has(b_id):
				continue
			for target in candidates:
				var tc: int = target.system_id
				if tc == sa or tc == b_id:
					continue
				if not own_adj[b_id].has(tc):
					continue
				if _ai_shield_line_exists(state, sa, tc):
					continue
				if _count_ai_shield_lines(state, tc) >= ShipTypes.MAX_SHIELD_LINES_PER_SYSTEM:
					continue
				var dist: float = source.position.distance_to(target.position)
				if dist > UniverseGenerator.MAX_SYSTEM_DISTANCE:
					continue
				return {"source": sa, "target": tc}

	# Try to pair candidates with neighbors
	for source in candidates:
		for target in candidates:
			if source.system_id >= target.system_id:
				continue  # Avoid duplicates
			var dist = source.position.distance_to(target.position)
			if dist > UniverseGenerator.MAX_SYSTEM_DISTANCE:
				continue
			if _ai_shield_line_exists(state, source.system_id, target.system_id):
				continue
			return {"source": source.system_id, "target": target.system_id}

	# Try pairing with non-frontier owned systems that have batteries
	for source in candidates:
		for other in state["owned_systems"]:
			if other.system_id == source.system_id:
				continue
			if other.battery_count < ShipTypes.SHIELD_MIN_BATTERIES:
				continue
			if other.production_mode == StarSystem.ProductionMode.SHIELD_ACTIVATE:
				continue
			if _count_ai_shield_lines(state, other.system_id) >= ShipTypes.MAX_SHIELD_LINES_PER_SYSTEM:
				continue
			var dist = source.position.distance_to(other.position)
			if dist > UniverseGenerator.MAX_SYSTEM_DISTANCE:
				continue
			if _ai_shield_line_exists(state, source.system_id, other.system_id):
				continue
			return {"source": source.system_id, "target": other.system_id}

	# L1: try system↔station pairs as fallback
	for source in candidates:
		for station in state["own_stations"]:
			if not station["operative"]:
				continue
			if station["battery_count"] < ShipTypes.SHIELD_MIN_BATTERIES:
				continue
			if station.get("shield_activating", false):
				continue
			var stn_eid: int = station["id"] + ShipTypes.STATION_ID_OFFSET
			if _count_ai_shield_lines(state, stn_eid) >= ShipTypes.MAX_SHIELD_LINES_PER_SYSTEM:
				continue
			if _ai_shield_line_exists(state, source.system_id, stn_eid):
				continue
			var dist = source.position.distance_to(station["position"])
			if dist > UniverseGenerator.MAX_SYSTEM_DISTANCE:
				continue
			return {"source": source.system_id, "station_target": station["id"]}

	return {}


static func _execute_economy(state: Dictionary) -> Dictionary:
	var production_changes: Array = []
	var fleet_orders: Array = []
	var avg_prod: float = _avg_production(state)
	var total_f: int = _total_fighters(state)
	var my_total_prod: float = 0.0
	for sys in state["owned_systems"]:
		my_total_prod += sys.production_rate
	var enemy_prod_est: float = 0.0
	for known in state["known_systems"]:
		if known["owner_id"] >= 0 and known["owner_id"] != state["player_id"]:
			enemy_prod_est += known.get("production_rate", 3)
	var prod_advantage: bool = enemy_prod_est > 0.0 and my_total_prod > enemy_prod_est * 1.3
	var stall: int = state.get("expansion_stall_turns", 0)
	# B2: buildup mode signals we've identified a good target — switch to fighters early
	# Also trigger when Economy has ≥3 systems all at prod 3+ (ready to fight)
	# C3: OR instead of AND — Economy triggers attack mode on either condition alone
	var econ_ready: bool = state["owned_systems"].size() >= 3 or avg_prod >= 3.0
	var attack_mode: bool = _all_upgraded(state) or avg_prod >= 4.0 or total_f >= 30 or prod_advantage or stall >= 3 or state.get("buildup_mode", false) or econ_ready

	# H4: when approaching dominance threshold, build one battery to reduce rebellion risk
	var h4_battery_added: bool = false
	if state.get("own_dominance", -1.0) >= 1.2:
		for sys in state["owned_systems"]:
			if sys.battery_count < 1 and sys.production_rate >= 3 and not sys.is_rebel:
				production_changes.append({"system_id": sys.system_id, "mode": StarSystem.ProductionMode.BATTERY_BUILD})
				h4_battery_added = true
				break

	# G1 (Economy): in attack mode, build bombers when fighter surplus exceeds garrison needs
	var econ_bomber_surplus: bool = _total_fighters(state) > state["owned_systems"].size() * 8
	var econ_bomber_safe: bool = not state.get("buildup_mode", false)
	var econ_bomber_slot: bool = attack_mode and state["owned_systems"].size() >= 4 \
		and econ_bomber_surplus and econ_bomber_safe \
		and _total_bombers(state) * 3 < _total_fighters(state)
	var econ_bomber_assigned: bool = false

	for sys in state["owned_systems"]:
		if h4_battery_added and sys.battery_count < 1:
			continue  # Let H4 system build its battery
		if not attack_mode:
			if sys.production_rate < ShipTypes.MAX_PRODUCTION_RATE and sys.production_mode != StarSystem.ProductionMode.UPGRADE:
				production_changes.append({"system_id": sys.system_id, "mode": StarSystem.ProductionMode.UPGRADE})
			elif sys.production_rate >= ShipTypes.MAX_PRODUCTION_RATE and sys.production_mode != StarSystem.ProductionMode.FIGHTERS:
				production_changes.append({"system_id": sys.system_id, "mode": StarSystem.ProductionMode.FIGHTERS})
		else:
			# Assign one hinterland MAX-prod system to bombers
			if econ_bomber_slot and not econ_bomber_assigned \
					and not _is_frontier(sys, state) \
					and sys.production_rate >= ShipTypes.MAX_PRODUCTION_RATE:
				if sys.production_mode != StarSystem.ProductionMode.BOMBERS:
					production_changes.append({"system_id": sys.system_id, "mode": StarSystem.ProductionMode.BOMBERS})
				econ_bomber_assigned = true
				continue
			if sys.production_mode != StarSystem.ProductionMode.FIGHTERS:
				production_changes.append({"system_id": sys.system_id, "mode": StarSystem.ProductionMode.FIGHTERS})

	var neutrals: Array = _get_known_neutrals(state)
	var enemies: Array = _get_known_enemies(state)
	var weakest: int = _weakest_enemy_player(state)

	# Strike Package: track bomber precision-strike state across turns
	var econ_cur_turn: int = state.get("current_turn", 0)
	var econ_strike_tid: int = state.get("bomber_strike_target_id", -1)
	var econ_strike_turn: int = state.get("bomber_strike_sent_turn", -1)
	var econ_strike_pending: bool = econ_strike_tid >= 0
	var econ_follow_up_ready: bool = econ_strike_pending \
		and (econ_cur_turn - econ_strike_turn) >= BOMBER_STRIKE_FOLLOW_UP_DELAY
	if econ_strike_pending and not econ_follow_up_ready:
		state["new_ai_state"]["bomber_strike_target_id"] = econ_strike_tid
		state["new_ai_state"]["bomber_strike_sent_turn"] = econ_strike_turn

	if not attack_mode:
		# Defend owned systems even while building up economy
		_add_threat_response(state, fleet_orders, 4)
		# C1: counter-attack depleted enemies even in build-up phase
		if not state.get("recently_attacked", {}).is_empty():
			_add_counter_attack_orders(state, fleet_orders, 4)
		_add_interior_forwarding(state, fleet_orders, 4)
		for sys in state["owned_systems"]:
			if sys.fighter_count <= 4:
				continue
			if _has_fleet_targeting_from(state, sys.system_id):
				continue
			# Priority expansion to high-value neutrals — K1: prefer safe corridors
			if neutrals.size() > 0:
				var near: Dictionary = _find_best_expansion_target(sys.position, neutrals, state, true)
				if not near.is_empty() and _neutral_is_attackable(sys, near, 0.6, 4):
					var order: Dictionary = _build_fleet_order(sys, near["system_id"], 0.6, 0.0, 4)
					if not order.is_empty():
						fleet_orders.append(order)
	else:
		# Launch bomber strike if idle and bombers ready (parallel to normal fighter attacks)
		if not econ_strike_pending and _total_bombers(state) >= BOMBER_STRIKE_MIN_BOMBERS:
			var bt: Dictionary = _find_battery_rich_target(state, enemies)
			if not bt.is_empty():
				if _add_bomber_strike(state, fleet_orders, bt["system_id"], 3):
					state["new_ai_state"]["bomber_strike_target_id"] = bt["system_id"]
					state["new_ai_state"]["bomber_strike_sent_turn"] = econ_cur_turn
					econ_strike_pending = true
					econ_strike_tid = bt["system_id"]
		# Coordinated attack — always fires; after follow-up delay, focus on strike target
		var main_econ_owner: int = -1
		if enemies.size() > 0:
			var attack_targets: Array = enemies
			if econ_follow_up_ready and econ_strike_tid >= 0:
				var focused: Array = enemies.filter(func(e): return e["system_id"] == econ_strike_tid)
				if not focused.is_empty():
					attack_targets = focused
			if attack_targets.size() == enemies.size():  # not focused on strike target
				var nemesis: int = state.get("nemesis_id", -1)
				if nemesis >= 0:
					var nm: Array = enemies.filter(func(e): return e["owner_id"] == nemesis)
					if not nm.is_empty():
						attack_targets = nm
						main_econ_owner = nemesis
				elif weakest >= 0:
					var weak: Array = enemies.filter(func(e): return e["owner_id"] == weakest)
					if not weak.is_empty():
						attack_targets = weak
						main_econ_owner = weakest
			if main_econ_owner < 0 and not attack_targets.is_empty():
				main_econ_owner = attack_targets[0]["owner_id"]
			# F3: garrison=4 in attack_mode (vs 6 in build-mode) — stronger attack waves
			var chosen_tid: int = _add_coordinated_attack(state, fleet_orders, attack_targets, 4, 0.7)
			state["new_ai_state"]["attack_target_id"] = chosen_tid
			if chosen_tid < 0 or chosen_tid != state.get("attack_target_id", -1):
				state["new_ai_state"]["attack_target_age"] = 0
		# B3: opportunistic secondary attacks on a different front
		_add_opportunistic_attacks(state, fleet_orders, main_econ_owner, 4)
		# Mop up remaining neutrals — F2: skip in buildup_mode to concentrate force
		# K1: prefer safe corridors even in attack mode
		if not state.get("buildup_mode", false):
			for sys in state["owned_systems"]:
				if sys.fighter_count <= 6 and sys.bomber_count <= 0:
					continue
				if _has_fleet_targeting_from(state, sys.system_id):
					continue
				if neutrals.size() > 0:
					var target: Dictionary = _find_best_expansion_target(sys.position, neutrals, state, true)
					if not target.is_empty() and _neutral_is_attackable(sys, target, 0.6, 6):
						var order: Dictionary = _build_fleet_order(sys, target["system_id"], 0.6, 1.0, 6)
						if not order.is_empty():
							fleet_orders.append(order)
		_add_interior_forwarding(state, fleet_orders, 6)

	return {"production_changes": production_changes, "fleet_orders": fleet_orders}


## Bomber tactic (FUT-40 C): anti-fortification disruptor. High bomber share (~parity in ship
## counts), surgical strikes on battery/shield-rich targets, bombers carried in main attacks and
## projected at long range (bombers ignore the travel-morale penalty). Fighters provide garrison,
## escort and neutral expansion; bombers do the breaking.
static func _execute_bomber(state: Dictionary) -> Dictionary:
	var production_changes: Array = []
	var fleet_orders: Array = []
	var neutrals: Array = _get_known_neutrals(state)
	var enemies: Array = _get_known_enemies(state)
	var failed: Dictionary = state.get("failed_attacks", {})

	var under_attack: bool = not state.get("recently_attacked", {}).is_empty()
	var twa: int = state.get("turns_without_attack", 0)
	twa = 0 if under_attack else mini(twa + 1, 20)
	state["new_ai_state"]["turns_without_attack"] = twa
	var offensive_window: bool = twa >= 5
	var _s_scale: float = state["new_ai_state"].get("stalemate_scale", 1.0)

	# ── Production: bomber-heavy ───────────────────────────────────────────────
	# Keep producing bombers until counts reach parity (tb < tf). Bombers are half-rate, so this
	# yields roughly half the FLEET as bombers. Enemy frontier builds 2 batteries (defense) then
	# fighters. Below-MAX systems upgrade when stocked, else fighters. Interior MAX systems → bombers.
	var bomber_rounds: Dictionary = state["new_ai_state"]["bomber_mode_rounds"]
	var tf: int = _total_fighters(state)
	var tb: int = _total_bombers(state)
	# Cap bomber share at ~1/3 of the fleet (tb*2 < tf). A 50% share (tb < tf) left too few
	# fighters to conquer/hold — games stalled (48% timeout). All interior MAX systems still
	# feed bombers, so the bomber force builds up far faster than Balanced's single slot.
	var want_bombers: bool = tb * 2 < tf
	for sys in state["owned_systems"]:
		var sid_str: String = str(sys.system_id)
		if sys.production_mode == StarSystem.ProductionMode.BOMBERS:
			bomber_rounds[sid_str] = bomber_rounds.get(sid_str, 0) + 1
		else:
			bomber_rounds.erase(sid_str)

		if _is_enemy_frontier(sys, state) and sys.battery_count < 2:
			if sys.production_mode != StarSystem.ProductionMode.BATTERY_BUILD:
				production_changes.append({"system_id": sys.system_id, "mode": StarSystem.ProductionMode.BATTERY_BUILD})
			continue
		if sys.production_rate < ShipTypes.MAX_PRODUCTION_RATE:
			if sys.fighter_count >= 30 or sys.production_mode == StarSystem.ProductionMode.UPGRADE:
				if sys.production_mode != StarSystem.ProductionMode.UPGRADE:
					production_changes.append({"system_id": sys.system_id, "mode": StarSystem.ProductionMode.UPGRADE})
			elif sys.production_mode != StarSystem.ProductionMode.FIGHTERS:
				production_changes.append({"system_id": sys.system_id, "mode": StarSystem.ProductionMode.FIGHTERS})
			continue
		# MAX prod: frontier makes fighters (garrison/escort), interior makes bombers
		if _is_frontier(sys, state):
			if sys.production_mode != StarSystem.ProductionMode.FIGHTERS:
				production_changes.append({"system_id": sys.system_id, "mode": StarSystem.ProductionMode.FIGHTERS})
		elif want_bombers:
			if sys.production_mode != StarSystem.ProductionMode.BOMBERS:
				production_changes.append({"system_id": sys.system_id, "mode": StarSystem.ProductionMode.BOMBERS})
		else:
			# Hold a bomber batch at least 2 rounds before switching back to fighters
			var rounds_in_bomber: int = bomber_rounds.get(sid_str, 0)
			if sys.production_mode == StarSystem.ProductionMode.BOMBERS and rounds_in_bomber < 2:
				pass
			elif sys.production_mode != StarSystem.ProductionMode.FIGHTERS:
				production_changes.append({"system_id": sys.system_id, "mode": StarSystem.ProductionMode.FIGHTERS})

	# ── Defense ────────────────────────────────────────────────────────────────
	var threat_garrison: int = 8 if under_attack else 5
	_add_threat_response(state, fleet_orders, threat_garrison, true)
	if under_attack:
		_add_counter_attack_orders(state, fleet_orders, 6)

	# ── Neutral expansion (fighters) ───────────────────────────────────────────
	if neutrals.size() > 0:
		for sys in state["owned_systems"]:
			if sys.fighter_count <= 12:
				continue
			if _has_fleet_targeting_from(state, sys.system_id):
				continue
			var near: Dictionary = _find_best_expansion_target(sys.position, neutrals, state, true)
			if not near.is_empty() and _neutral_is_attackable(sys, near, 0.7, 12):
				var order: Dictionary = _build_fleet_order(sys, near["system_id"], 0.7, 0.0, 12)
				if not order.is_empty():
					fleet_orders.append(order)

	# ── Bomber strike package — fires aggressively at fortified targets ─────────
	var cur_turn: int = state.get("current_turn", 0)
	var strike_tid: int = state.get("bomber_strike_target_id", -1)
	var strike_turn: int = state.get("bomber_strike_sent_turn", -1)
	var strike_pending: bool = strike_tid >= 0
	var follow_up_ready: bool = strike_pending and (cur_turn - strike_turn) >= BOMBER_STRIKE_FOLLOW_UP_DELAY
	if strike_pending and not follow_up_ready:
		state["new_ai_state"]["bomber_strike_target_id"] = strike_tid
		state["new_ai_state"]["bomber_strike_sent_turn"] = strike_turn
	# Lower bomber threshold than other tactics (10 vs BOMBER_STRIKE_MIN_BOMBERS): striking is core here
	if not strike_pending and _total_bombers(state) >= 10:
		var bt: Dictionary = _find_battery_rich_target(state, enemies)
		if bt.is_empty() and not enemies.is_empty():
			bt = enemies[0]
		if not bt.is_empty() and _add_bomber_strike(state, fleet_orders, bt["system_id"], 3):
			state["new_ai_state"]["bomber_strike_target_id"] = bt["system_id"]
			state["new_ai_state"]["bomber_strike_sent_turn"] = cur_turn
			strike_pending = true
			strike_tid = bt["system_id"]

	# ── Coordinated attack carrying bombers, long range (no morale penalty) ─────
	if enemies.size() > 0:
		var attack_targets: Array = enemies
		if follow_up_ready and strike_tid >= 0:
			var focused: Array = enemies.filter(func(e): return e["system_id"] == strike_tid)
			if not focused.is_empty():
				attack_targets = focused
		# range mult 3.0 (vs 2.5 default): bombers ignore morale; bomber_fraction 0.7
		var chosen_tid: int = _add_coordinated_attack(state, fleet_orders, attack_targets, 5, 0.7, 3.0, 0.7)
		state["new_ai_state"]["attack_target_id"] = chosen_tid
		if chosen_tid < 0 or chosen_tid != state.get("attack_target_id", -1):
			state["new_ai_state"]["attack_target_age"] = 0

	# ── Per-system fallback: send fighters + all bombers at the nearest enemy ───
	for sys in state["owned_systems"]:
		if sys.fighter_count <= 5:
			continue
		if _has_fleet_targeting_from(state, sys.system_id):
			continue
		if enemies.size() > 0 and sys.fighter_count > 10:
			var per_sys_threshold: float = (1.4 if offensive_window else 1.7) * _s_scale
			var target: Dictionary = _find_nearest_untargeted(sys.position, enemies, state)
			if not target.is_empty() and _can_overpower_adj(sys.fighter_count - 5, target, per_sys_threshold, failed):
				var order: Dictionary = _build_fleet_order(sys, target["system_id"], 0.7, 1.0, 5)
				if not order.is_empty():
					fleet_orders.append(order)

	# FUT-42: hit-and-run raids — project interior bombers at fortified/economic targets (they return)
	_add_bomber_raids(state, fleet_orders)

	_add_interior_forwarding(state, fleet_orders, 5)

	return {"production_changes": production_changes, "fleet_orders": fleet_orders}


## FUT-42: Bomber-tactic raids. Sends interior bomber stockpiles (+ light escort) as hit-and-run
## raids (raid=true) on battery-rich / high-production enemy systems within extended range (bombers
## ignore the morale penalty). The fleet survives and returns — low-risk economic/battery harassment.
## Bounded to `max_raids` per turn. Test feature (FUT-42 AI integration).
static func _add_bomber_raids(state: Dictionary, fleet_orders: Array, max_raids: int = 2) -> void:
	var enemies: Array = _get_known_enemies(state)
	if enemies.is_empty():
		return
	var raids_sent: int = 0
	for sys in state["owned_systems"]:
		if raids_sent >= max_raids:
			break
		if sys.bomber_count < 6:
			continue  # need a meaningful bomber payload
		if _has_fleet_targeting_from(state, sys.system_id):
			continue
		# Pick the most worthwhile raid target in extended range (production + battery snipe value).
		var best: Dictionary = {}
		var best_score: float = 0.0
		for e in enemies:
			if _has_fleet_targeting(state, e["system_id"]):
				continue
			var d: float = sys.position.distance_to(e["position"])
			if d > UniverseGenerator.MAX_SYSTEM_DISTANCE * 2.5:
				continue
			var bat: int = e.get("battery_count", -1)
			var score: float = float(e.get("production_rate", 3))
			if bat >= 2:
				score += float(bat) * 2.0  # battery-rich systems are prime snipe targets
			score = score / maxf(1.0, d / 200.0)
			if score > best_score:
				best_score = score
				best = e
		if best.is_empty():
			continue
		# Send all bombers + a light escort (absorbs battery fire); keep a small garrison.
		var escort: int = clampi(sys.fighter_count - 5, 0, sys.bomber_count)
		fleet_orders.append({
			"source_id": sys.system_id, "target_id": best["system_id"],
			"fighters": escort, "bombers": sys.bomber_count, "raid": true,
		})
		raids_sent += 1


static func _execute_balanced(state: Dictionary) -> Dictionary:
	var neutrals: Array = _get_known_neutrals(state)

	if neutrals.size() > 0:
		state["new_ai_state"]["phase"] = "balanced_mid"
		return _execute_balanced_mid(state)
	else:
		state["new_ai_state"]["phase"] = "balanced_late"
		return _execute_balanced_late(state)



static func _execute_balanced_mid(state: Dictionary) -> Dictionary:
	var production_changes: Array = []
	var fleet_orders: Array = []

	# G1 (Balanced Mid): build bombers in offensive_window when fighter surplus is safe.
	# Only hinterland MAX-prod systems; target ~25% bomber ratio (tb×3 < tf).
	# offensive_window used as gate: calm phase = safe to divert one system from fighters.
	var bal_mid_twa_pre: int = state.get("turns_without_attack", 0)
	var bal_mid_under_attack_pre: bool = not state.get("recently_attacked", {}).is_empty()
	var bal_mid_offensive_window: bool = not bal_mid_under_attack_pre and bal_mid_twa_pre >= 5
	var bal_mid_bomber_surplus: bool = _total_fighters(state) > state["owned_systems"].size() * 8
	var bal_mid_bomber_slot: bool = state["owned_systems"].size() >= 5 \
		and bal_mid_bomber_surplus \
		and not state.get("buildup_mode", false) \
		and _total_bombers(state) * 3 < _total_fighters(state)
	var bal_mid_bomber_assigned: bool = false

	for sys in state["owned_systems"]:
		# P1: build batteries only at MAX production (no fighter turn wasted).
		# At MAX prod, a battery turn doesn't reduce fighter output long-term.
		# Below MAX: fighters until 40 stockpile, then upgrade.
		if sys.production_rate >= ShipTypes.MAX_PRODUCTION_RATE:
			if _is_enemy_frontier(sys, state) and sys.battery_count < 2:
				if sys.production_mode != StarSystem.ProductionMode.BATTERY_BUILD:
					production_changes.append({"system_id": sys.system_id, "mode": StarSystem.ProductionMode.BATTERY_BUILD})
			elif bal_mid_bomber_slot and not bal_mid_bomber_assigned \
					and not _is_frontier(sys, state):
				if sys.production_mode != StarSystem.ProductionMode.BOMBERS:
					production_changes.append({"system_id": sys.system_id, "mode": StarSystem.ProductionMode.BOMBERS})
				bal_mid_bomber_assigned = true
			elif sys.production_mode != StarSystem.ProductionMode.FIGHTERS:
				production_changes.append({"system_id": sys.system_id, "mode": StarSystem.ProductionMode.FIGHTERS})
		elif sys.production_rate < ShipTypes.MAX_PRODUCTION_RATE:
			# Upgrade only when well-stocked (40 fighters) — avoid starving production early
			var has_stockpile: bool = sys.fighter_count >= 40 \
				or sys.production_mode == StarSystem.ProductionMode.UPGRADE
			if has_stockpile:
				if sys.production_mode != StarSystem.ProductionMode.UPGRADE:
					production_changes.append({"system_id": sys.system_id, "mode": StarSystem.ProductionMode.UPGRADE})
			elif sys.production_mode != StarSystem.ProductionMode.FIGHTERS:
				production_changes.append({"system_id": sys.system_id, "mode": StarSystem.ProductionMode.FIGHTERS})

	var neutrals: Array = _get_known_neutrals(state)
	var enemies: Array = _get_known_enemies(state)
	var failed_attacks: Dictionary = state.get("failed_attacks", {})
	var reconquest: Dictionary = state.get("reconquest_targets", {})
	var attack_count: Dictionary = state.get("attack_count", {})

	# C2: track safe turns (no attacks) — unlock offensive window after 5 calm turns
	var under_attack: bool = not state.get("recently_attacked", {}).is_empty()
	var twa: int = state.get("turns_without_attack", 0)
	twa = 0 if under_attack else mini(twa + 1, 20)
	state["new_ai_state"]["turns_without_attack"] = twa
	var offensive_window: bool = twa >= 5

	# V4: under active attack boost garrison; C2: offensive window reduces it
	# Garrison 8 (was 12) under attack: still defensive but allows counter-attacks sooner
	var threat_garrison: int = 8 if under_attack else (4 if offensive_window else 5)

	# V5/P5: prod_scale=true — high-prod frontier systems keep proportionally more fighters
	_add_threat_response(state, fleet_orders, threat_garrison, true)

	# C1: counter-attack depleted enemy systems immediately after defending
	if under_attack:
		_add_counter_attack_orders(state, fleet_orders, 6)

	# V3: immediate reconquest of recently lost systems — lower threshold than normal attack
	for sys in state["owned_systems"]:
		if sys.fighter_count <= 6:
			continue
		if _has_fleet_targeting_from(state, sys.system_id):
			continue
		for known in enemies:
			if not reconquest.has(known["system_id"]):
				continue
			if _can_overpower_adj(sys.fighter_count - 6, known, 1.5, failed_attacks):
				var order: Dictionary = _build_fleet_order(sys, known["system_id"], 0.7, 0.0, 6)
				if not order.is_empty():
					fleet_orders.append(order)
					break

	# C4: worn-down target pass — systems repeatedly attacked (≥2×) mean attacker burned
	# resources there; counter at ratio 1.0 on any nearby depleted enemy system
	var depleted_for_c4: Dictionary = state.get("depleted_systems", {})
	if not depleted_for_c4.is_empty():
		for sys in state["owned_systems"]:
			if attack_count.get(sys.system_id, 0) < 2:
				continue
			if sys.fighter_count <= 4:
				continue
			if _has_fleet_targeting_from(state, sys.system_id):
				continue
			for known in enemies:
				if not depleted_for_c4.has(known["system_id"]):
					continue
				if sys.position.distance_to(known["position"]) > UniverseGenerator.MAX_SYSTEM_DISTANCE:
					continue
				if not _can_overpower_adj(sys.fighter_count - 4, known, 1.0, failed_attacks):
					continue
				var order: Dictionary = _build_fleet_order(sys, known["system_id"], 0.8, 0.0, 4)
				if not order.is_empty():
					fleet_orders.append(order)
					break

	# Neutral expansion FIRST — claim nearby neutrals before committing to enemy attacks.
	# Running before the coordinated attack ensures frontier systems with fighters can expand
	# rather than being stripped by the coordinated attack fraction.
	# P2: garrison 12 for expansion — only well-stocked systems expand so outposts arrive
	# with enough fighters to survive initial counter-attacks (was 4 → over-expanded, thin).
	if neutrals.size() > 0:
		for sys in state["owned_systems"]:
			if sys.fighter_count <= 12:
				continue
			if _has_fleet_targeting_from(state, sys.system_id):
				continue
			var already_committed: bool = false
			for o in fleet_orders:
				if o.get("source_id", -1) == sys.system_id:
					already_committed = true
					break
			if already_committed:
				continue
			# K1: prefer safe corridors away from known enemies
			var near: Dictionary = _find_best_expansion_target(sys.position, neutrals, state, true)
			if not near.is_empty() and _neutral_is_attackable(sys, near, 0.7, 12):
				var order: Dictionary = _build_fleet_order(sys, near["system_id"], 0.7, 0.0, 12)
				if not order.is_empty():
					fleet_orders.append(order)

	# Strike Package: send bomber precision-strike opportunistically; track for follow-up focus.
	# Fighter attacks are NOT suppressed — bombers operate in parallel.
	var bal_cur_turn: int = state.get("current_turn", 0)
	var bal_strike_tid: int = state.get("bomber_strike_target_id", -1)
	var bal_strike_turn: int = state.get("bomber_strike_sent_turn", -1)
	var bal_strike_pending: bool = bal_strike_tid >= 0
	var bal_follow_up_ready: bool = bal_strike_pending \
		and (bal_cur_turn - bal_strike_turn) >= BOMBER_STRIKE_FOLLOW_UP_DELAY
	if bal_strike_pending and not bal_follow_up_ready:
		state["new_ai_state"]["bomber_strike_target_id"] = bal_strike_tid
		state["new_ai_state"]["bomber_strike_sent_turn"] = bal_strike_turn
	# Launch new strike if idle and bombers ready
	if not bal_strike_pending and _total_bombers(state) >= BOMBER_STRIKE_MIN_BOMBERS:
		var bt: Dictionary = _find_battery_rich_target(state, enemies)
		if not bt.is_empty():
			if _add_bomber_strike(state, fleet_orders, bt["system_id"], 3):
				state["new_ai_state"]["bomber_strike_target_id"] = bt["system_id"]
				state["new_ai_state"]["bomber_strike_sent_turn"] = bal_cur_turn
				bal_strike_pending = true
				bal_strike_tid = bt["system_id"]

	# E4: coordinated attack — always fires; after follow-up delay, focus on the strike target
	# attack_garrison decoupled from threat_garrison: defense reserves 8 under attack,
	# but attack sources only need 5 (interior systems, not the frontier being attacked).
	# S1: stalemate_scale reduces threshold when expansion stalls (mutual deterrence break)
	var _s_scale: float = state["new_ai_state"].get("stalemate_scale", 1.0)
	var attack_garrison: int = 5  # always 5 for attack source; threat_garrison protects frontier
	var attack_fraction: float = 0.65 if under_attack else 0.75
	var coord_threshold: float = (1.8 if offensive_window else 2.2) * _s_scale
	# FUT-43 (Balanced focus): like Rush, concentrate the coordinated attack on ONE enemy owner
	# (nemesis, else weakest) instead of spreading across every front. Multi-front sprawl is the
	# root cause of Balanced's mid-game collapse (strong 1v1, weak FFA): it over-expands early,
	# can't hold thin conquests, and bleeds out. Single-target focus lets it convert its lead.
	var bal_focus_owner: int = state.get("nemesis_id", -1)
	if bal_focus_owner < 0:
		bal_focus_owner = _weakest_enemy_player(state)
	# Enemies belonging to the focus owner (fall back to all enemies if none are known).
	var bal_focus_enemies: Array = enemies
	if bal_focus_owner >= 0:
		var _fe: Array = enemies.filter(func(e): return e["owner_id"] == bal_focus_owner)
		if not _fe.is_empty():
			bal_focus_enemies = _fe
	if enemies.size() > 0:
		var attack_targets: Array = bal_focus_enemies
		if bal_follow_up_ready and bal_strike_tid >= 0:
			var focused: Array = enemies.filter(func(e): return e["system_id"] == bal_strike_tid)
			if not focused.is_empty():
				attack_targets = focused
		var chosen_tid: int = _add_coordinated_attack(state, fleet_orders, attack_targets, attack_garrison, attack_fraction, coord_threshold)
		state["new_ai_state"]["attack_target_id"] = chosen_tid
		if chosen_tid < 0 or chosen_tid != state.get("attack_target_id", -1):
			state["new_ai_state"]["attack_target_age"] = 0

	# Per-system fallback: enemy attacks for systems not yet committed. FUT-43: restrict to the
	# focus owner so frontier systems reinforce the single front instead of each peeling off to
	# their own nearest enemy (the multi-front sprawl that thins the empire).
	for sys in state["owned_systems"]:
		if sys.fighter_count <= 4:
			continue
		if _has_fleet_targeting_from(state, sys.system_id):
			continue
		var already_committed: bool = false
		for o in fleet_orders:
			if o.get("source_id", -1) == sys.system_id:
				already_committed = true
				break
		if already_committed:
			continue
		# C2: offensive window lowers threshold; S1: stalemate_scale reduces further
		var per_sys_threshold: float = (1.3 if offensive_window else 1.7) * _s_scale
		if enemies.size() > 0 and sys.fighter_count > 10:
			var target: Dictionary = _find_nearest_untargeted(sys.position, bal_focus_enemies, state)
			if not target.is_empty() and _can_overpower_adj(sys.fighter_count - 5, target, per_sys_threshold, failed_attacks):
				var order: Dictionary = _build_fleet_order(sys, target["system_id"], 0.75, 1.0, 5)
				if not order.is_empty():
					fleet_orders.append(order)

	# B3: opportunistic secondary attacks on a different front
	_add_opportunistic_attacks(state, fleet_orders, bal_focus_owner, 4)

	# Push surplus from interior to frontier
	_add_interior_forwarding(state, fleet_orders, 5)

	return {"production_changes": production_changes, "fleet_orders": fleet_orders}


static func _execute_balanced_late(state: Dictionary) -> Dictionary:
	var production_changes: Array = []
	var fleet_orders: Array = []
	var tf: int = _total_fighters(state)
	var tb: int = _total_bombers(state)
	var bomber_rounds: Dictionary = state["new_ai_state"]["bomber_mode_rounds"]

	for sys in state["owned_systems"]:
		var sid_str: String = str(sys.system_id)
		if sys.production_mode == StarSystem.ProductionMode.BOMBERS:
			bomber_rounds[sid_str] = bomber_rounds.get(sid_str, 0) + 1
		else:
			bomber_rounds.erase(sid_str)

		# Enemy-adjacent: keep 2 batteries then fighters
		if _is_enemy_frontier(sys, state) and sys.battery_count < 2:
			if sys.production_mode != StarSystem.ProductionMode.BATTERY_BUILD:
				production_changes.append({"system_id": sys.system_id, "mode": StarSystem.ProductionMode.BATTERY_BUILD})
			continue
		# Interior: upgrade production rate — don't cancel ongoing upgrades
		if not _is_frontier(sys, state) and sys.production_rate < ShipTypes.MAX_PRODUCTION_RATE:
			if sys.production_mode != StarSystem.ProductionMode.UPGRADE:
				production_changes.append({"system_id": sys.system_id, "mode": StarSystem.ProductionMode.UPGRADE})
			continue

		var threshold: float = 2.5 if sys.production_mode == StarSystem.ProductionMode.BOMBERS else 2.0
		var need_bombers: bool = tb * threshold < tf and tf > 10
		var rounds_in_bomber: int = bomber_rounds.get(sid_str, 0)
		# Batch timing: don't switch away from BOMBERS before 2 rounds
		if sys.production_mode == StarSystem.ProductionMode.BOMBERS and not need_bombers and rounds_in_bomber < 2:
			pass  # Stay in BOMBERS to complete the batch
		elif need_bombers and sys.production_mode != StarSystem.ProductionMode.BOMBERS:
			production_changes.append({"system_id": sys.system_id, "mode": StarSystem.ProductionMode.BOMBERS})
		elif not need_bombers and sys.production_mode != StarSystem.ProductionMode.FIGHTERS:
			production_changes.append({"system_id": sys.system_id, "mode": StarSystem.ProductionMode.FIGHTERS})

	var enemies: Array = _get_known_enemies(state)
	var neutrals: Array = _get_known_neutrals(state)
	var weakest: int = _weakest_enemy_player(state)
	var nemesis: int = state.get("nemesis_id", -1)

	# C2: track safe turns — unlock offensive window after 5 calm turns
	var under_attack: bool = not state.get("recently_attacked", {}).is_empty()
	var twa: int = state.get("turns_without_attack", 0)
	twa = 0 if under_attack else mini(twa + 1, 20)
	state["new_ai_state"]["turns_without_attack"] = twa
	var offensive_window: bool = twa >= 5

	# V4: under active attack boost garrison (8, was 12 — allows counter-attacks sooner)
	var threat_garrison: int = 8 if under_attack else (4 if offensive_window else 5)

	# Threat response — CRITICAL: reinforce frontier systems under attack
	_add_threat_response(state, fleet_orders, threat_garrison, true)

	# C1: counter-attack depleted enemy systems immediately after defending
	if under_attack:
		_add_counter_attack_orders(state, fleet_orders, 6)

	# Prefer nemesis over weakest; fall back through enemies to neutrals
	var targets: Array = []
	if nemesis >= 0:
		targets = enemies.filter(func(e): return e["owner_id"] == nemesis)
	if targets.is_empty() and weakest >= 0:
		targets = enemies.filter(func(e): return e["owner_id"] == weakest)
	if targets.is_empty():
		targets = enemies
	if targets.is_empty():
		targets = neutrals

	# Coordinated attack on best enemy target
	# attack_garrison decoupled from threat_garrison (same as balanced_mid fix)
	# S1: stalemate_scale breaks late-game deterrence
	var _s_scale: float = state["new_ai_state"].get("stalemate_scale", 1.0)
	var main_late_owner: int = nemesis if nemesis >= 0 else weakest
	var attack_garrison: int = 5  # always 5 for attack source
	var attack_fraction: float = 0.65 if under_attack else 0.75
	var coord_threshold: float = (1.8 if offensive_window else 2.2) * _s_scale
	if enemies.size() > 0:
		var attack_targets: Array = targets if not targets.is_empty() else enemies
		if main_late_owner < 0 and not attack_targets.is_empty():
			main_late_owner = attack_targets[0]["owner_id"]
		var chosen_tid: int = _add_coordinated_attack(state, fleet_orders, attack_targets, attack_garrison, attack_fraction, coord_threshold)
		state["new_ai_state"]["attack_target_id"] = chosen_tid
		if chosen_tid < 0 or chosen_tid != state.get("attack_target_id", -1):
			state["new_ai_state"]["attack_target_age"] = 0

	# B3: opportunistic secondary attacks on a different front
	_add_opportunistic_attacks(state, fleet_orders, main_late_owner, 6)

	# Mop up remaining neutrals and any enemy targets not hit by coordinated attack
	for sys in state["owned_systems"]:
		if sys.fighter_count <= 6 and sys.bomber_count <= 0:
			continue
		if _has_fleet_targeting_from(state, sys.system_id):
			continue
		var already_committed: bool = false
		for o in fleet_orders:
			if o.get("source_id", -1) == sys.system_id:
				already_committed = true
				break
		if already_committed:
			continue
		if targets.size() > 0:
			var target: Dictionary = _find_nearest_untargeted(sys.position, targets, state)
			if not target.is_empty():
				if target.get("owner_id", -1) >= 0 and not _can_overpower(sys.fighter_count - 6, target, 1.2):
					continue
				var order: Dictionary = _build_fleet_order(sys, target["system_id"], 0.75, 0.8, 6)
				if not order.is_empty():
					fleet_orders.append(order)

	_add_interior_forwarding(state, fleet_orders, 6)
	return {"production_changes": production_changes, "fleet_orders": fleet_orders}


# ── Shield helpers (FUT-19) ──────────────────────────────────────

static func _count_ai_shield_lines(state: Dictionary, system_id: int) -> int:
	var count: int = 0
	for line in state["shield_lines"]:
		if line["system_a"] == system_id or line["system_b"] == system_id:
			count += 1
	for act in state["shield_activations"]:
		if act["system_a"] == system_id or act["system_b"] == system_id:
			count += 1
	return count


static func _ai_shield_line_exists(state: Dictionary, id_a: int, id_b: int) -> bool:
	for line in state["shield_lines"]:
		if (line["system_a"] == id_a and line["system_b"] == id_b) or \
		   (line["system_a"] == id_b and line["system_b"] == id_a):
			return true
	for act in state["shield_activations"]:
		if (act["system_a"] == id_a and act["system_b"] == id_b) or \
		   (act["system_a"] == id_b and act["system_b"] == id_a):
			return true
	return false


static func _ai_can_add_structure(state: Dictionary) -> bool:
	# Build adjacency from existing lines + activations for this owner
	var pid = state["player_id"]
	var adj: Dictionary = {}
	for line in state["shield_lines"]:
		if line["owner_id"] != pid:
			continue
		var a = line["system_a"]
		var b = line["system_b"]
		if not adj.has(a):
			adj[a] = []
		if not adj.has(b):
			adj[b] = []
		adj[a].append(b)
		adj[b].append(a)
	for act in state["shield_activations"]:
		if act["owner_id"] != pid:
			continue
		var a = act["system_a"]
		var b = act["system_b"]
		if not adj.has(a):
			adj[a] = []
		if not adj.has(b):
			adj[b] = []
		adj[a].append(b)
		adj[b].append(a)

	# Count connected components
	if adj.is_empty():
		return true
	var visited: Dictionary = {}
	var count: int = 0
	for node in adj:
		if visited.has(node):
			continue
		count += 1
		var queue: Array = [node]
		visited[node] = true
		while queue.size() > 0:
			var current = queue.pop_front()
			for neighbor in adj.get(current, []):
				if not visited.has(neighbor):
					visited[neighbor] = true
					queue.append(neighbor)
	return count < ShipTypes.MAX_SHIELD_STRUCTURES


## Calculate a penalty cost for sending to a target that crosses enemy shield lines.
## Returns a multiplier >= 1.0 (higher = more penalized).
static func _ai_path_shield_cost(state: Dictionary, source_pos: Vector2, target_pos: Vector2) -> float:
	var cost: float = 1.0
	for line in state["shield_lines"]:
		if line["owner_id"] == state["player_id"]:
			continue
		var sys_a = state["all_systems"][line["system_a"]]
		var sys_b = state["all_systems"][line["system_b"]]
		if Combat.segments_intersect(source_pos, target_pos,
									 sys_a.position, sys_b.position):
			var distance = sys_a.position.distance_to(sys_b.position)
			var density = Combat.calculate_shield_density(distance)
			cost += density * 3.0  # Significant penalty per crossing
	return cost


# ── Station helpers (FUT-20) ─────────────────────────────────────

## Add station-related fleet orders and actions to the result.
## Handles material delivery, enemy station attacks, and station building.
static func _add_station_orders(state: Dictionary, result: Dictionary) -> void:
	var pid = state["player_id"]
	var own_stations: Array = state["own_stations"]
	var enemy_stations: Array = state["enemy_stations"]
	var enemies: Array = _get_known_enemies(state)

	# L2: Reinforce own operative stations with low garrison when enemy is nearby
	for station in own_stations:
		if not station["operative"]:
			continue
		if station["fighter_count"] >= 5:
			continue
		var stn_target_id: int = station["id"] + ShipTypes.STATION_ID_OFFSET
		if _has_fleet_targeting(state, stn_target_id):
			continue
		var threatened: bool = false
		for enemy in enemies:
			if enemy["position"].distance_to(station["position"]) <= UniverseGenerator.MAX_SYSTEM_DISTANCE * 1.5:
				if int(enemy.get("fighter_count", 0)) > station["fighter_count"]:
					threatened = true
					break
		if not threatened:
			continue
		var best_sys: StarSystem = null
		var min_dist: float = INF
		for sys in state["owned_systems"]:
			if sys.fighter_count <= 6:
				continue
			var dist: float = sys.position.distance_to(station["position"])
			if dist < min_dist and dist <= UniverseGenerator.MAX_SYSTEM_DISTANCE * 1.5:
				min_dist = dist
				best_sys = sys
		if best_sys:
			result["fleet_orders"].append({
				"source_id": best_sys.system_id,
				"target_id": stn_target_id,
				"fighters": min(5, best_sys.fighter_count - 4),
				"bombers": 0,
			})

	# 1. Send material to stations under construction
	for station in own_stations:
		if station["operative"]:
			continue
		var station_target_id = station["id"] + ShipTypes.STATION_ID_OFFSET
		if _has_fleet_targeting(state, station_target_id):
			continue
		# Find nearest system with enough fighters to send
		var best_sys: StarSystem = null
		var best_dist: float = INF
		for sys in state["owned_systems"]:
			if sys.fighter_count <= 8:
				continue
			var dist = sys.position.distance_to(station["position"])
			if dist < best_dist:
				best_dist = dist
				best_sys = sys
		if best_sys:
			var send_count = min(best_sys.fighter_count - 4, ShipTypes.STATION_BUILD_PER_ROUND)
			if send_count > 0:
				result["fleet_orders"].append({
					"source_id": best_sys.system_id,
					"target_id": station_target_id,
					"fighters": send_count,
					"bombers": 0,
				})

	# 2. Send material to stations building batteries
	for station in own_stations:
		if not station["operative"] or not station["building_battery"]:
			continue
		var station_target_id = station["id"] + ShipTypes.STATION_ID_OFFSET
		if _has_fleet_targeting(state, station_target_id):
			continue
		var best_sys: StarSystem = null
		var best_dist: float = INF
		for sys in state["owned_systems"]:
			if sys.fighter_count <= 6:
				continue
			var dist = sys.position.distance_to(station["position"])
			if dist < best_dist:
				best_dist = dist
				best_sys = sys
		if best_sys:
			var send_count = min(best_sys.fighter_count - 4, ShipTypes.STATION_BATTERY_PER_ROUND)
			if send_count > 0:
				result["fleet_orders"].append({
					"source_id": best_sys.system_id,
					"target_id": station_target_id,
					"fighters": send_count,
					"bombers": 0,
				})

	# 3. Attack enemy stations with garrison or nearby threat
	# I5: BOMBER tactic includes bombers in station attacks
	var tactic = state["tactic"]
	for station in enemy_stations:
		if not station["operative"]:
			continue
		var station_target_id = station["id"] + ShipTypes.STATION_ID_OFFSET
		if _has_fleet_targeting(state, station_target_id):
			continue
		var garrison = station["fighter_count"] + station["bomber_count"]
		for sys in state["owned_systems"]:
			if sys.fighter_count <= 8:
				continue
			var dist = sys.position.distance_to(station["position"])
			if dist > UniverseGenerator.MAX_SYSTEM_DISTANCE * 2:
				continue
			# Need enough to overcome garrison + batteries
			var needed = garrison + station["battery_count"] * 3 + 5
			if sys.fighter_count - 6 >= needed:
				var send_bombers: int = 0
				result["fleet_orders"].append({
					"source_id": sys.system_id,
					"target_id": station_target_id,
					"fighters": min(sys.fighter_count - 6, needed + 4),
					"bombers": send_bombers,
				})
				break

	# 4. Station building — Fortress only. Other tactics need fighters for survival/offense.
	if tactic == Player.AiTactic.FORTRESS:
		_ai_consider_station_build(state, result)

	# 5. I4: Station battery building for all tactics (not just Fortress)
	# L3: skip if station has garrison fighters and enemy is nearby (garrison would be consumed)
	for station in own_stations:
		if not station["operative"] or station["battery_count"] >= ShipTypes.STATION_MAX_BATTERIES or station["building_battery"]:
			continue
		if station["fighter_count"] > 0:
			var near_enemy: bool = false
			for enemy in enemies:
				if enemy["position"].distance_to(station["position"]) <= UniverseGenerator.MAX_SYSTEM_DISTANCE * 1.5:
					near_enemy = true
					break
			if near_enemy:
				continue
		result["station_actions"].append({"type": "build_battery", "station_id": station["id"]})
		break  # One at a time


## AI decides whether to build a station and where.
static func _ai_consider_station_build(state: Dictionary, result: Dictionary) -> void:
	var pid = state["player_id"]
	var own_stations: Array = state["own_stations"]

	if own_stations.size() >= ShipTypes.MAX_STATIONS_PER_PLAYER:
		return

	# Only build late-game: local expansion exhausted, large fighter surplus, not under attack.
	# FUT-40 A: gate on *reachable* neutrals (within frontier reach), not all known neutrals —
	# far/unreachable known neutrals (FoW memory) must not block station building forever.
	var neutrals: Array = _get_known_neutrals(state)
	var neutral_reach: float = UniverseGenerator.MAX_SYSTEM_DISTANCE * 1.5
	for n in neutrals:
		var n_pos: Vector2 = n["position"]
		for sys in state["owned_systems"]:
			if sys.position.distance_to(n_pos) <= neutral_reach:
				return  # a reachable neutral exists — expand into it first
	if state.get("recently_attacked", {}).size() > 0:
		return
	if state["owned_systems"].size() < 5:
		return
	var total_f = _total_fighters(state)
	if total_f < 60:
		return

	# Find a good position: midpoint between frontier systems, extending territory
	var best_pos = _find_station_build_position(state)
	if best_pos != Vector2.ZERO:
		result["station_actions"].append({"type": "build_station", "position": best_pos})


## Find a good position for AI to build a station.
## L4: tries multiple angles and distances from the frontier toward the nearest enemy.
static func _find_station_build_position(state: Dictionary) -> Vector2:
	# FUT-40 A2: prefer a defensive gap-filling position (bridge a shield-line gap) when one exists
	var def_pos: Vector2 = _find_defensive_station_position(state)
	if def_pos != Vector2.ZERO:
		return def_pos
	return _find_forward_station_position(state)


## Forward (offensive-staging) station position: a spot toward the nearest enemy from the frontier,
## so fighters can stage closer and strike distant/otherwise-unreachable stars with less morale loss.
## Split out of _find_station_build_position (behaviour unchanged) so the LLM tool_options can offer the
## FORWARD and DEFENSIVE candidates as two distinct, role-tagged choices (FUT-37 §27 / #134).
static func _find_forward_station_position(state: Dictionary) -> Vector2:
	var all_systems = state["all_systems"]
	var all_stations = state["all_stations"]

	# Find frontier systems
	var frontier: Array = []
	for sys in state["owned_systems"]:
		if _is_frontier(sys, state):
			frontier.append(sys)

	if frontier.is_empty():
		return Vector2.ZERO

	var enemies = _get_known_enemies(state)
	if enemies.is_empty():
		return Vector2.ZERO

	# Pick the frontier system closest to an enemy
	var best_frontier: StarSystem = null
	var best_enemy_dist: float = INF
	for sys in frontier:
		for enemy in enemies:
			var dist = sys.position.distance_to(enemy["position"])
			if dist < best_enemy_dist:
				best_enemy_dist = dist
				best_frontier = sys

	if not best_frontier:
		return Vector2.ZERO

	# Find nearest enemy to this frontier system
	var nearest_enemy_pos = Vector2.ZERO
	var min_dist_e = INF
	for enemy in enemies:
		var dist = best_frontier.position.distance_to(enemy["position"])
		if dist < min_dist_e:
			min_dist_e = dist
			nearest_enemy_pos = enemy["position"]

	var base_dir = (nearest_enemy_pos - best_frontier.position).normalized()

	# L4: try multiple angle/distance combinations instead of one fixed candidate
	for angle_deg in [0, -25, 25, -50, 50]:
		var dir = base_dir.rotated(deg_to_rad(float(angle_deg)))
		for frac in [0.8, 0.6, 1.0]:
			var candidate = best_frontier.position + dir * (UniverseGenerator.MAX_SYSTEM_DISTANCE * frac)

			# Validate: minimum distance to all systems and stations
			var too_close = false
			for sys in all_systems:
				if candidate.distance_to(sys.position) < UniverseGenerator.MIN_SYSTEM_DISTANCE:
					too_close = true
					break
			if too_close:
				continue
			for station in all_stations:
				if candidate.distance_to(station["position"]) < UniverseGenerator.MIN_SYSTEM_DISTANCE:
					too_close = true
					break
			if too_close:
				continue

			# Validate: within range of own system or operative station
			var in_range = false
			for sys in state["owned_systems"]:
				if candidate.distance_to(sys.position) <= UniverseGenerator.MAX_SYSTEM_DISTANCE:
					in_range = true
					break
			if not in_range:
				for station in state["own_stations"]:
					if station["operative"] and candidate.distance_to(station["position"]) <= UniverseGenerator.MAX_SYSTEM_DISTANCE:
						in_range = true
						break
			if not in_range:
				continue

			return candidate

	return Vector2.ZERO


## FUT-40 A2: find a position that bridges a shield-line gap between two owned battery-rich
## systems too far apart for a direct line (distance in (MAX, 2×MAX)). A station at their
## midpoint makes both legs (system↔station) shield-capable. Requires ≥1 frontier endpoint
## so it closes an actual defensive gap rather than decorating the interior.
static func _find_defensive_station_position(state: Dictionary) -> Vector2:
	var owned: Array = state["owned_systems"]
	var min_bat: int = ShipTypes.SHIELD_MIN_BATTERIES
	var max_d: float = UniverseGenerator.MAX_SYSTEM_DISTANCE
	var min_d: float = UniverseGenerator.MIN_SYSTEM_DISTANCE
	for i in range(owned.size()):
		var a = owned[i]
		if a.battery_count < min_bat:
			continue
		for j in range(i + 1, owned.size()):
			var b = owned[j]
			if b.battery_count < min_bat:
				continue
			var d: float = a.position.distance_to(b.position)
			# Too close → direct line already possible; too far → midpoint legs exceed range
			if d <= max_d or d > 2.0 * max_d:
				continue
			if not _is_frontier(a, state) and not _is_frontier(b, state):
				continue
			var mid: Vector2 = (a.position + b.position) * 0.5
			# Validate placement: not too close to any existing system or station
			var ok: bool = true
			for sys in state["all_systems"]:
				if mid.distance_to(sys.position) < min_d:
					ok = false
					break
			if ok:
				for st in state["all_stations"]:
					if mid.distance_to(st["position"]) < min_d:
						ok = false
						break
			if ok:
				return mid
	return Vector2.ZERO


# ── AL-59–AL-68: Diplomacy helpers ────────────────────────────────────────────

## AL-67: Returns IDs of players who own known enemy systems (owner_id >= 0, != self).
## Rebel / neutral systems (owner_id < 0) are excluded automatically.
static func _get_known_enemies_filtered(state: Dictionary) -> Array:
	var enemies: Dictionary = {}
	var pid: int = state["player_id"]
	for entry in state["known_systems"]:
		var oid: int = entry.get("owner_id", -1)
		if oid >= 0 and oid != pid:
			enemies[oid] = true
	return enemies.keys()


## Returns IDs of all alliance partners of player_id from the raw alliances array — active OR under
## notice, matching AL-23a's binding rule (main.gd `_alliance_binds`).
##
## #60: this list was already "everything not dissolved" while the ENGINE demanded status ==
## "active" everywhere, so for the length of a notice period the AI planned as if the alliance held
## while the engine treated the two as strangers — the AI would not target a partner a human could
## already attack. The engine now binds through the notice period too, which settles the
## disagreement in this side's favour. Stated as the binding rule rather than left as a
## "not dissolved" proxy so the next reader can see it is deliberate.
static func _get_ally_ids(player_id: int, alliances: Array) -> Array:
	var ids: Array = []
	for al in alliances:
		var st: String = str(al.get("status", ""))
		if st != "active" and st != "terminating":
			continue
		if al.get("player_a") == player_id:
			ids.append(al["player_b"])
		elif al.get("player_b") == player_id:
			ids.append(al["player_a"])
	return ids


## AL-64: Returns true if the tactic is eligible for diplomacy (not RUSH).
static func _can_use_diplomacy(tactic: int) -> bool:
	return tactic != Player.AiTactic.RUSH


## AL-61: Evaluate whether to accept an incoming alliance offer.
## Returns true (approve) or false (cancel).
## ToDo #172 — "" = annehmen, sonst der Grund der ABLEHNUNG als Token. Vorher ein `bool`, und damit war
## die häufigste Handlung im ganzen Diplomatiepfad im Log unsichtbar: am gemischten Tisch verwarf allein
## AI-70 (Zahlung im Term) **51,9 %** aller LLM-Angebote, ohne dass `games.jsonl` ein Wort darüber verlor
## (`docs/sim-runs/mixed-table-171`). Dieselbe Reparatur wie AL-83 für die Kündigung, eine Ebene früher.
static func _offer_refusal_reason(state: Dictionary, tactic: int, partner_id: int,
		neg: Dictionary = {}) -> String:
	if not _can_use_diplomacy(tactic):
		return "no_diplomacy"
	# ⚠ ToDo #172 / FUT-49 §7.7 Weg 1 — AI-70 war zu grob, und zwar auf ZWEI Arten.
	#
	# Es lehnte jede Zahlung in BEIDE Richtungen ab. Eine EINGEHENDE Zahlung ist aber ein Geschenk — sie
	# abzulehnen war nie begründbar, es fiel nur nie auf, weil im reinen Heuristik-Betrieb niemand Terme
	# stellt (AI-70 verhindert das auf beiden Seiten).
	#
	# Und die Begründung selbst ist überholt: `main._auto_alliance_logistics()` / dasselbe in
	# `game_session` laufen VOR dem Zustimmen und klemmen die ausgehende Zahlung auf das, was das reichste
	# eigene System hergibt. Die Lieferung kann nicht scheitern. Was bleibt, ist die einzige Frage, die
	# eine KI hier wirklich beantworten muss: **ist mir der Preis zu hoch?**
	if not neg.is_empty():
		var terms: Dictionary = neg.get("terms", {})
		var is_a: bool = int(neg.get("player_a", -1)) == state["player_id"]
		var out_f: int = int(terms.get("pay_a_fighters" if is_a else "pay_b_fighters", 0))
		var out_b: int = int(terms.get("pay_a_bombers" if is_a else "pay_b_bombers", 0))
		if out_f > 0 or out_b > 0:
			var price: float = float(out_f) + float(out_b) * 1.5
			var own: float = 0.0
			for sys in state.get("owned_systems", []):
				own += float(sys.fighter_count) + float(sys.bomber_count) * 1.5
			for fl in state.get("my_fleets", []):
				own += float(fl.fighter_count) + float(fl.bomber_count) * 1.5
			if own <= 0.0 or price > own * ShipTypes.ALLY_MAX_PAYMENT_SHARE:
				return "price_too_high"
		# FUT-49 Stufe 4 (AL-95) — and the same question for the OTHER contract number: is this pact
		# longer than one I would sign?
		#
		# ⚠ This is the coherence AL-76 is about, one term further in. Having taught the AI to ask for a
		# SHORT pact when it towers over the partner, letting it accept a 40-turn one from the same
		# position would be the entry contradicting the exit — the defect this project has now found in
		# four different rules. Refused only where its own proposal rule says SHORT, so a middling board
		# never triggers it.
		#
		# ⚠ ONE direction only, and that asymmetry is the point: a pact SHORTER than the weak side wanted
		# is still better than none (it can be renewed), whereas one LONGER than the strong side wanted
		# takes away exactly the option it signed for. Refusing both ways would have been symmetry for
		# its own sake and would have cost the weak player the pact it needs most.
		#
		# ⚠ The bar is the LONG rung, not "longer than I would have asked". The strict reading was built
		# first and measured (`docs/sim-runs/pact-term-174`): it refuses a MIDDLE offer too, which is what
		# a partner proposes whenever its own fogged view of the board reads as even — 2493 refusals, and
		# shared wins fell 297 -> 251. Refusing the middle is not the conflict §3 describes; being asked to
		# be tied in for the LONG term while holding the board is. `WRS_ABLATE=strict_term_refusal`
		# restores the strict reading so the two can be compared out of one binary.
		var want: Dictionary = AllianceRules.proposed_contract(
			state.get("owned_systems", []).size(), _estimated_systems_of(state, partner_id))
		var offered_term: int = int(terms.get("term_rounds", 0))
		var too_long_bar: int = ShipTypes.ALLIANCE_TERM_SHORT if _ablated("strict_term_refusal") \
			else ShipTypes.ALLIANCE_TERM_LONG - 1
		# FUT-49 §4 (AL-107) — Telemetrie ist ein PREIS, kein Zutrittskriterium: "Telemetrie ist teurer
		# als Schiffe und sollte entsprechend mehr Laufzeit erkaufen; 40 Runden gegen vollstaendige
		# Telemetrie hat die richtige Groessenordnung." Wer mir also laufende Einsicht gewaehrt, darf
		# mich laenger binden.
		#
		# ⚠ NUR nach oben. Die Schranke zu SENKEN, weil zu wenig Sicht geboten wird, waere ein
		# Gegenangebot anstelle einer ZUSAGE — und genau daran ist der erste 5d-Versuch gescheitert:
		# gemessen erzeugt ein Gegenangebot Pakte, wenn es eine ABSAGE ersetzt (698 -> 913), und kostet
		# sie, wenn es eine Zusage unterbricht (855 gegen 913 bei 3,6-mal so vielen Gegenangeboten).
		#
		# ⚠ Dieselbe Einseitigkeit wie bei AL-96 direkt darueber, und aus demselben Grund: ein Pakt,
		# der KUERZER ist als gewuenscht, bleibt besser als keiner.
		# ⚠ Die Schranke BLEIBT. Sie ganz aufzuheben hiess, der Schwache setzt "Sicht gegen lange Dauer"
		# 1:1 durch — gemessen: Pakte 4,62 -> 3,85 und geteilte Siege 0,33 -> 0,24. Wer wenig Macht hat,
		# bekommt seine Forderung nicht in voller Hoehe; er muss Kompromisse eingehen. Die Sicht wirkt
		# darum im GEGENANGEBOT (eine Sprosse mehr Laufzeit), nicht als Freibrief hier.
		if not _ablated("varied_terms") and offered_term > 0 \
				and int(want["term_rounds"]) == ShipTypes.ALLIANCE_TERM_SHORT \
				and offered_term > too_long_bar:
			return "term_too_long"
	var pid: int = state["player_id"]
	# Reject if on cooldown with this partner
	var cooldowns: Dictionary = state["new_ai_state"].get("alliance_cooldowns", {})
	if cooldowns.has(partner_id) and (cooldowns[partner_id] as int) > state["current_turn"]:
		return "cooldown"
	# ToDo #137 — actual aggression, not mere visibility. `_get_known_enemies_filtered` returns every
	# SCOUTED player, so this used to refuse any offer from a neighbour — the only kind of partner a pact
	# is worth having. It was parked while the MP scenario failed; #140 found the real cause (the server
	# dropped every human offer to an AI) and the block is gone.
	# ⚠ ToDo #152 — RECENT, not ever. This read `attacker_history`, which is never forgiven, so one attack
	# in turn 3 refused every offer from that player for the rest of the game. Measured: 5.6 % of candidate
	# checks barred in turns 1-10, 95.2 % in turns 71-80. It also contradicted the exit, which treats the
	# same record as a discount — an entry may be stricter than an exit without breaking the #151 property,
	# but it costs pacts, and this one cost nearly all of them.
	if _is_current_aggressor(state, partner_id):
		return "attacks_me_now"
	# ToDo #147/#149 — and do not accept what we would leave next turn either. Same rule, other direction.
	# ⚠ The PREFERENCE for a smaller partner is deliberately NOT applied here: refusing a good offer
	# because a hypothetically better one might exist would leave the AI waiting for an offer nobody is
	# obliged to make. Only the hard reasons bar an acceptance.
	var _wl: String = _would_leave_at_once(state, partner_id, state.get("tactic", tactic))
	if not _wl.is_empty():
		return "would_leave:" + _wl
	# Reject if already allied (should not happen, but guard it)
	if partner_id in _get_ally_ids(pid, state["alliances"]):
		return "already_allied"
	# Accept: alliance is free and can't hurt (payment is always 0 for AI)
	return ""


## AL-62/AL-63: Strength of a player estimated from known/owned systems.
## Uses fighter_count + bomber_count * 1.5; "?" values count as 0.
static func _compute_known_strength(state: Dictionary, player_id: int) -> float:
	var pid: int = state["player_id"]
	if player_id == pid:
		var s := 0.0
		for sys in state["owned_systems"]:
			s += sys.fighter_count + sys.bomber_count * 1.5
		for fleet in state["my_fleets"]:
			s += fleet.fighter_count + fleet.bomber_count * 1.5
		return s
	# For others: sum visible systems
	var s := 0.0
	for entry in state["known_systems"]:
		if entry.get("owner_id", -1) != player_id:
			continue
		var f = entry.get("fighter_count", 0)
		var b = entry.get("bomber_count", 0)
		s += (float(f) if f is int else 0.0) + (float(b) if b is int else 0.0) * 1.5
	return s


## AL-62: Should the AI terminate its active alliance with partner_id?
## Terminates if: partner dominates (strength > own * 1.5) OR partner
## is also allied with a known enemy of the AI (conflict of interest) OR
## TODO-92: betray-to-win — an ally is ultimately a rival, and while the alliance holds you cannot
## attack them. When a SHARED win is NOT enabled, staying allied to the last rival is a permanent
## stalemate (nobody can win). So break the alliance to go for the solo win when either (a) only you
## and this ally remain uneliminated, or (b) you are the clear stronger party (own >= partner * 1.5)
## and few rivals remain — you no longer need the pact and must beat them to win.
## ToDo #151 — the boolean wrapper. Everything below reports WHICH rule fired, because the entry side has
## returned reasons since #147 and a bool cannot be checked against a token. It also ends the ad-hoc
## instrumentation: the probe that finally found the churn cause was a temporary patch, and the two repairs
## before it aimed at rules that turned out to fire zero times.
static func _evaluate_terminate_alliance(state: Dictionary, partner_id: int) -> bool:
	return _terminate_reason(state, partner_id) != ""


## "" = stay. Otherwise the token of the reason to leave; the same vocabulary `_would_leave_at_once` uses
## for the entry, so the two can be compared name by name (tools/alliance_consistency_test.gd).
## How many of this player's systems the viewer can SEE. The fog bias is the honest one and the same the
## exit rule has always carried: what the viewer has not scouted does not count against it.
##
## ⚠ Shared between the termination rule and Stufe 4's contract choice on purpose — "how big is this
## player next to me" must give the same answer in both, or the AI would propose a long pact to a partner
## its own exit rule already counts as outgrowing it.
## ToDo #186 — wie gross ist dieser Rivale WIRKLICH? `_seen_systems_of` zaehlt nur, was ich GESEHEN
## habe, und ging bis hierher roh in `proposed_contract`/`proposed_telemetry`. Der Nenner der Quote
## (`owned_systems.size()`) ist dabei meine EXAKTE Zahl. Eine Quote aus einer Wahrheit und einer
## systematisch zu kleinen Schaetzung ist einseitig verzerrt — und zwar so, dass sich jeder fuer den
## Groesseren haelt.
##
## ⚠ GEMESSEN (939 Pakte): die KI hielt sich 527 mal fuer den Groesseren und war es 376 mal. Sich zu
## ueberschaetzen war ELFMAL haeufiger als sich zu unterschaetzen (191 gegen 17); "ich bin der Kleinere"
## wurde 30 mal geglaubt und war 157 mal wahr. Nur 62 % der Einschaetzungen stimmten. Das ist dieselbe
## Bauform wie #158: die Kennzahl driftet im NENNER, nicht in der Zahl.
##
## Der Ausgleich benutzt NUR legitimes Wissen: die Kartengroesse (`all_systems.size()` — die Karte ist
## sichtbar), meine eigene Zahl, und was ich mir gemerkt habe. ⚠ `all_systems[i].owner_id` waere
## Grundwahrheit und ist hier ausdruecklich TABU.
##
## ⚠ Unbeobachtete Systeme sind nicht automatisch gegnerisch — viele sind neutral, und ihr Anteil
## faellt im Spielverlauf. Sie den Rivalen zuzuschreiben waere eine Ueberkorrektur. Der Anteil wird
## darum aus dem GESEHENEN Teil geschaetzt und nicht als Konstante gesetzt; damit korrigiert sich der
## Schaetzer im Spielverlauf von selbst.
static func _estimated_systems_of(state: Dictionary, player_id: int) -> int:
	var seen: int = _seen_systems_of(state, player_id)
	if _ablated("no_size_prior"):
		return seen
	var total: int = (state.get("all_systems", []) as Array).size()
	var mine: int = (state.get("owned_systems", []) as Array).size()
	var known: Array = state.get("known_systems", [])
	var seen_others: int = known.size()
	var unseen: int = total - mine - seen_others
	if unseen <= 0 or seen_others <= 0:
		return seen   # frueh im Spiel gibt es nichts, woraus sich ein Anteil schaetzen liesse
	var me: int = int(state.get("player_id", -1))
	var rival_seen: int = 0
	for k in known:
		var o: int = int(k.get("owner_id", -1)) if k is Dictionary else int(k.owner_id)
		if o >= 0 and o != me:
			rival_seen += 1
	var rivals: int = 0
	for pl in state.get("players_info", []):
		var elim: bool = bool(pl.get("is_eliminated", false)) if pl is Dictionary else bool(pl.is_eliminated)
		var pid_i: int = int(pl.get("id", -1)) if pl is Dictionary else int(pl.id)
		if not elim and pid_i != me:
			rivals += 1
	if rivals <= 0:
		return seen
	var share: float = float(rival_seen) / float(seen_others)
	# ⚠ NICHT gleichmaessig auf alle Rivalen. Der erste Anlauf tat das und verdoppelte die Aufloesungen
	# (1,57 -> 2,94, p < 0,00001): dieselbe Funktion traegt `outgrows_me`, und ein VERBUENDETER ist gut
	# sichtbar (er gewaehrt ja Telemetrie). Fuer ihn war `gesehen` schon richtig — die Korrektur machte
	# ihn kuenstlich groesser und liess "mein Partner ueberfluegelt mich" staendig feuern.
	#
	# Die Schlussfolgerung gilt fuer einen Gegner, ueber den man NICHTS weiss. Also bekommt die
	# unbeobachtete Masse, wer wenig gesehen wurde; bei gut ausgeleuchteten Spielern geht sie gegen null.
	var w_sum: float = 0.0
	for pl2 in state.get("players_info", []):
		var el2: bool = bool(pl2.get("is_eliminated", false)) if pl2 is Dictionary else bool(pl2.is_eliminated)
		var id2: int = int(pl2.get("id", -1)) if pl2 is Dictionary else int(pl2.id)
		if el2 or id2 == me:
			continue
		w_sum += 1.0 / (1.0 + float(_seen_systems_of(state, id2)))
	if w_sum <= 0.0:
		return seen
	var w_mine: float = 1.0 / (1.0 + float(seen))
	var extra: int = int(round(float(unseen) * share * (w_mine / w_sum)))
	# Nie mehr als ueberhaupt uebrig ist, und nie weniger als ich schon gesehen habe.
	return mini(seen + maxi(0, extra), maxi(seen, total - mine))


## FUT-49 §7.6 — die beiden Eingaenge der Telemetrie-Regel, und beide sind NICHT die Groesse.
##
## `ignorance` = Anteil der geschaetzten Masse dieses Partners, den ich nie gesehen habe. Gemessen
## streut er innerhalb JEDES Groessenzweigs ueber den vollen Bereich (Quartile 0,00-0,67 / 0,00-0,50 /
## 0,00-0,33) — zu wissen, ob ich der Groessere bin, sagt also fast nichts darueber, wie blind ich bin.
##
## ⚠ Nicht `buildup_mode` mit Bedrohung verwechseln: "hat mich angegriffen" und "defensiv" sind an
## dieser Entscheidungsstelle bei 0 % der Faelle aktiv, weil die KI Angreifern gar keinen Pakt anbietet.
## Der naheliegende Kandidat Bedrohungslage existiert hier schlicht nicht.
static func _telemetry_inputs(state: Dictionary, partner_id: int) -> Dictionary:
	var seen: int = _seen_systems_of(state, partner_id)
	var est: int = _estimated_systems_of(state, partner_id)
	var ign: float = 1.0
	if est > 0:
		ign = clampf(1.0 - float(seen) / float(est), 0.0, 1.0)
	return {"ignorance": ign, "exposed": bool(state.get("buildup_mode", false))}


static func _seen_systems_of(state: Dictionary, player_id: int) -> int:
	var n: int = 0
	for k in state.get("known_systems", []):
		var o: int = int(k.get("owner_id", -1)) if k is Dictionary else int(k.owner_id)
		if o == player_id:
			n += 1
	return n


static func _terminate_reason(state: Dictionary, partner_id: int, hypothetical: bool = false) -> String:
	var pid: int = state["player_id"]
	var own_str: float = _compute_known_strength(state, pid)
	var partner_str: float = _compute_known_strength(state, partner_id)
	# ⚠ ToDo #150 — the FLEET-strength check that stood here is GONE.
	#
	# It read `partner_str > own_str * 1.5` and was the first thing this function asked. Instrumented over
	# 60 games it fired 46 of 62 terminations — more than every other reason together — and it is what kept
	# 56 % of all pacts alive for less than one turn, through both #147 and #149. Those two aligned entry
	# and exit on SYSTEMS; the trigger was measured in FLEETS, so neither touched it.
	#
	# Removed rather than mirrored at the entry, for two reasons:
	#   - `lead_bar` already asks "is this partner outgrowing me", in SYSTEMS — production, and therefore
	#     the actual path to the victory threshold. A fleet is spent the turn it attacks; a system is not.
	#   - fleets swing every turn, so the check fired on a partner who had merely just built ships. A
	#     condition that volatile cannot carry a decision that costs a notice period to reverse.
	#
	# ⚠ It sat before the persona gate on purpose: AL-62 self-protection applies to every persona, FORTRESS
	# included, and al69_test asserts exactly that. So the rule is NOT gone in substance — it moved into
	# `_lead_bar`, where FORTRESS now carries a 1.5 threshold in SYSTEMS. One rule, one measure, and the
	# entry mirrors it for free because both sides already ask that function.
	# ToDo #137 — three reasons FUT-49 §7 adds, from the same figures alliance_break_pressure() states to
	# the model, thresholded instead of narrated.
	#
	# ⚠ The check above already covers "the partner outgrew me", but in STRENGTH (fighters). These count
	# SYSTEMS, which is what production and therefore the dominance threshold are made of — a partner can
	# sit on twice my stars with a smaller fleet and still be the one who wins. Deliberately both, not a
	# duplicate.
	var sit_t: Dictionary = AllianceRules.front_situation(state)
	var mine_t: int = state.get("owned_systems", []).size()
	# ⚠ HIER bewusst das GESEHENE, nicht die Schaetzung (ToDo #186). Gemessen: mit der Schaetzung stieg
	# `outgrows_me` von 302 auf 521 Kuendigungen, und der Anteil der WIRKLICH ueberfluegelten fiel von
	# 82 % auf 68 % — die zusaetzlichen Kuendigungen waren etwa ein Muenzwurf.
	#
	# Der Grund ist die Lage, nicht die Formel: der Prior hilft, wo ich WENIG weiss (Terme mit einem
	# Fremden), und schadet, wo ich VIEL weiss. Ein Verbuendeter ist der bestbeobachtete Spieler
	# ueberhaupt — er gewaehrt mir ja Telemetrie —, dort ist `gesehen` bereits die bessere Zahl, und
	# geschaetzte Masse draufzulegen schiebt Paare grundlos ueber die Schwelle.
	#
	# ⚠ Und das ist mit Stufe 5 konsequent: wer keine Sicht gekauft hat, kann seinen Partner auch nicht
	# beurteilen. Die Unsicherheit ist dann der Preis, nicht ein Rechenfehler.
	var theirs_t: int = _seen_systems_of(state, partner_id)
	# ⚠ ...but FIRST the reason to STAY. Since #132 a shared win needs the bloc to have stood
	# SHARED_WIN_MIN_HOLD_TURNS, so a pact two turns from paying out is worth more than anything below.
	# Without this the heuristic would break its own victory — it has no other way to know one is coming.
	# ⚠ ToDo #151 — `not hypothetical`. This clause is the one thing the entry must NOT inherit from the
	# exit, and the delegation made it inherit it: asked about a pact that does not exist yet, the bloc it
	# would create is younger than the hold time and often already past 60 % of the visible map, so the
	# clause answered "a win is close, do not throw it away" and waved through every objection below —
	# a partner at twice my size included.
	#
	# It is a reason to KEEP something, not a reason to acquire it. The payout it protects only exists
	# because the pact has already been standing; a pact I have not signed has no hold time to lose.
	if bool(state.get("allied_victory", false)) and not hypothetical:
		var age_t: int = AllianceRules.bloc_age(state["player_id"], state["alliances"],
			int(state.get("current_turn", 0)))
		if age_t >= 0 and age_t < ShipTypes.SHARED_WIN_MIN_HOLD_TURNS:
			var members_t: Array = AllianceRules.intact_bloc_members(state["player_id"], state["alliances"])
			# ⚠ ToDo #158 — through the SHARED helper, and that repaired two independent errors at once.
			# This counted SYSTEMS over the player-owned ones it could see and compared them to a hard-coded
			# `0.6`. The victory rule divides PRODUCTION by ALL systems, neutral included, and its threshold
			# is 0.75 under dom75. So the clause fired on a pair holding two of four visible empire stars —
			# early game, with 16 of 20 systems still unclaimed — and refused, for the pact's first five
			# turns, EVERY reason to leave that the rules below could produce. It was the strongest clause in
			# the function and the one with the weakest basis.
			var sh_t: Dictionary = AllianceRules.bloc_share(state, members_t)
			var need_t: int = int(sh_t.get("need", 0))
			if members_t.size() >= 2 and need_t > 0 and int(sh_t.get("pct", 0)) >= need_t:
				return ""   # a win is close and the clock is still running — do not throw it away
	# ⚠ PERSONA-GATED, and it was not in the first version — the MP scenario caught it where the unit test
	# did not: FORTRESS is loyal (AL-69) and started breaking pacts the turn after signing them, because
	# these reasons fired for everyone. A reason to leave is not a reason for EVERY character to leave.
	#   BALANCED: acts on all three — the most willing.
	#   ECONOMY:  pragmatic, only the clearest case (the ally has run well away, >= 1.6x).
	#   FORTRESS: loyal, none of them; it leaves only for a grievance or the terminal deadlock above.
	var t_h: int = state.get("tactic", Player.AiTactic.BALANCED)
	# ToDo #147 — one rule, asked by both sides. See _lead_bar.
	var lead_bar: float = _lead_bar(t_h,
		(state["new_ai_state"].get("attacker_history", {}) as Dictionary).has(partner_id))
	# (1) the ally outgrew me: a partner that keeps pulling ahead is not a shield, it is the player I will
	# have to beat, and every turn inside the pact is a turn I cannot.
	if mine_t > 0 and theirs_t > 0 and float(theirs_t) / float(mine_t) >= lead_bar \
			and _lead_is_real(state, partner_id, mine_t, theirs_t, hypothetical):
		return "outgrows_me"
	# ⚠ ToDo #150 — the FORTRESS branch moved BELOW the size check. It sat above while the fortress had no
	# size threshold at all; now that AL-62 self-protection gives it 1.5, routing it away first meant the
	# rule could never fire for the one persona whose test names it.
	if t_h == Player.AiTactic.FORTRESS:
		return _terminate_grievance_reasons(state, partner_id)
	# (2) the pact fenced me in: no unclaimed system left within reach, and my remaining borders are all
	# allies. Then the alliance IS the thing stopping me — literally "es hindert mich nur".
	#
	# ⚠ ToDo #142 — ECONOMY used to return to the grievances just above this, so the one reason that is
	# entirely about GROWTH never reached the persona whose purpose is growth. It reads it soonest now.
	# ⚠ ToDo #151 — this asked `border.is_empty()`, i.e. "I border NOBODY", allies included. But you almost
	# always border the ally you just signed with — that is usually WHY you signed — so the condition was
	# unreachable and the rule was dead code. It fired 0 times in the 60-game probe, and I read that as "the
	# reason does not come up" when it actually meant "the reason cannot come up". What the comment above
	# always claimed, and what the entry side has checked correctly since #147, is: every border that is
	# left is an ALLY.
	if int(sit_t["free_near"]) <= _room_bar(t_h) and _only_allied_borders(state, sit_t):
		return "fenced_me_in"
	if t_h == Player.AiTactic.ECONOMY:
		# (3) is opportunism — siding with a weaker rival against an overmighty ally. Not this persona`s
		# move; it leaves over the ledger, not over an opening.
		return _terminate_grievance_reasons(state, partner_id)
	# ⚠ ToDo #151 — reason (3), "a weaker rival is free, side with them instead", is GONE because it had
	# become unreachable. #149 raised its threshold to `lead_bar` to stop it firing on every pact — but
	# that is character for character the condition of reason (1) above, which returns first. The coverage
	# guard in tools/alliance_consistency_test.gd found it: 0 of 11664 boards, while every other reason
	# fired thousands of times. It had been dead since #149 and no measurement could have shown it, since a
	# rule that never fires and a rule that was removed look identical from the outside.
	#
	# Its intent survives where it belongs: preferring the weaker of two candidates is a question for
	# partner CHOICE, and `_tie_better` has done exactly that per persona since #141. Termination is about
	# whether this pact still serves me, not about whether a nicer one might exist.
	return _terminate_grievance_reasons(state, partner_id)


## ToDo #151 — the room a persona insists on having. Asked by BOTH sides; the exit used to grade it
## (ECONOMY tolerates one star less) while the entry hard-coded `== 0`, so an ECONOMY could sign at one
## free star and drop the pact on the same board next turn. Same shape as the #150 fleet/systems split.
## ToDo #152 — "is this player attacking me AT THE MOMENT". The three places that used to ask
## `attacker_history.has(id)` ask this instead; `attacker_history` keeps its one remaining job, the
## `ALLY_GRUDGE_*` discount on patience inside a pact.
static func _is_current_aggressor(state: Dictionary, other_id: int) -> bool:
	var recent: Dictionary = state["new_ai_state"].get("recent_attackers", {})
	return recent.has(other_id) and int(recent[other_id]) > 0


## ToDo #159 — the two guards that turn "bigger than me" into "outgrowing me". Both measured in
## `docs/sim-runs/churn-reasons-159`; each has its own ablation switch so the three arms can be separated
## (`WRS_ABLATE=lead_floor`, `lead_baseline`, or both — both = the behaviour before #159).
##
## (2) THE ABSOLUTE FLOOR. `lead_bar` is a RATIO, and a ratio is a step function at a small denominator:
## with two systems of my own, 3:2 is already 1.5x — the same figure that describes a real lead at 30:20.
## Measured: 83 % of the boards where the rule fires have <= 3 own systems, and in 56 % one system fewer
## on the ally's side would not have triggered it. A floor of 1 would suppress nothing (integers over
## 1.25x already imply a gap of 1); 3 would wave through 4:2, an ally of double size, which is the case
## AL-62 exists for. So 2.
##
## (1) GROWTH AGAINST THE BASELINE, and only for a pact that EXISTS. For a HYPOTHETICAL one there is no
## baseline and none should be invented: the entry then keeps judging the partner's size in absolute
## terms, which is where AL-62 self-protection belongs and the only place it can still act. That is the
## deliberate price of this change — an ally that was always three times my size is tolerated once signed,
## and the entry is what has to refuse it.
static func _lead_is_real(state: Dictionary, partner_id: int, mine_t: int, theirs_t: int,
		hypothetical: bool) -> bool:
	if not _ablated("lead_floor") and theirs_t - mine_t < ShipTypes.ALLY_LEAD_MIN_GAP:
		return false
	if _ablated("lead_baseline"):
		return true
	# ⚠ ToDo #177 — A HYPOTHETICAL PACT HAS NO HISTORY, SO THE RULE CANNOT FIRE. Until now the entry
	# judged size ABSOLUTELY here (AL-84: "no baseline is invented"), which made it a rule of the entry's
	# own rather than the exit's — and AL-76 says the entry asks the exit rule ITSELF.
	#
	# Removing it here rather than special-casing `outgrows_me` at the call site matters: this is the only
	# caller, so the effect is identical, but the coherence AL-76 demands stays a property of the code
	# instead of an exception carved beside it.
	#
	# **Why it goes at all** (`docs/sim-runs/entry-veto-177`, decision taken with the user): the refusal
	# was blocking a move that PAYS. Among players ever at a 2.5x disadvantage — same exposure, different
	# choice — the one who signs with the giant is eliminated 46 % against 29 % and wins 11 % against 6 %,
	# almost all of it SHARED (59 of 61): 0.121 expected points against 0.083 under 3/1/0. Measured on the
	# arm: refusals 1824 -> 0, pacts 4241 -> 4855, shared wins 265 -> 291, solo wins 202 -> 174, decided
	# games unchanged at 467 vs 465, and timeouts, game length and the RUSH control all still.
	#
	# ⚠ The outcome mix moving from solo to shared is a DESIGN consequence, taken as one: the lever for it
	# is `SCORE_SOLO_WIN`/`SCORE_SHARED_WIN`, never a ban at the entry.
	# `WRS_ABLATE=entry_size_veto` restores the absolute judgement.
	if hypothetical:
		return _ablated("entry_size_veto")
	var base: Dictionary = state["new_ai_state"].get("ally_baseline", {})
	# ⚠ No baseline for an ACTIVE pact means the state builder did not run — falling back to the absolute
	# comparison keeps the old behaviour rather than silently never firing, and hdip asserts that the
	# baseline IS there, because a fallback nobody checks is how a rule quietly stops existing.
	if not base.has(partner_id):
		return true
	return float(theirs_t) / float(mine_t) - float(base[partner_id]) >= ShipTypes.ALLY_LEAD_GROWTH_STEP


static func _room_bar(tactic: int) -> int:
	return (ShipTypes.ALLY_ROOM_BAR_ECONOMY if tactic == Player.AiTactic.ECONOMY
		else ShipTypes.ALLY_ROOM_BAR_DEFAULT)


## True when every neighbour still within reach is an ally — the map is a wall and the pact is the wall.
static func _only_allied_borders(state: Dictionary, sit: Dictionary) -> bool:
	var allies: Array = _get_ally_ids(state["player_id"], state["alliances"])
	for o in (sit["border"] as Dictionary):
		if not int(o) in allies:
			return false
	return true


## The GRIEVANCE half of AL-62, split out by ToDo #137 so every persona can reach it while the
## "this pact hinders me" reasons stay gated. FORTRESS leaves only for these.
static func _terminate_grievance_reasons(state: Dictionary, partner_id: int) -> String:
	var own_str: float = _compute_known_strength(state, state["player_id"])
	var partner_str: float = _compute_known_strength(state, partner_id)
	# Conflict of interest: the partner is also allied with someone who has ATTACKED me.
	#
	# ⚠ ToDo #151 — this read `_get_known_enemies_filtered`, whose name promises enemies and whose body
	# returns every player whose system I have ever scouted. In a bloc of three that is always true of my
	# own co-member, so every bloc above a pair would have dissolved itself the turn it formed. It never
	# showed up in measurement because #150 was what first let pacts live long enough to build one — the
	# rule was a landmine armed by the previous fix, not a dormant bug.
	#
	# `attacker_history` is the same signal the entry uses for `allied_with_my_attacker`, so the two now
	# refuse and abandon the same partners.
	var partner_allies: Array = _get_ally_ids(partner_id, state["alliances"])
	for a_id in partner_allies:
		# ToDo #152 — the same recency the entry uses, so the two still refuse and abandon the same
		# partners (#151). A conflict of interest is with someone attacking me now, not with someone who
		# did once and has since been quiet for twenty turns.
		if int(a_id) != state["player_id"] and _is_current_aggressor(state, int(a_id)):
			return "allied_with_my_attacker"
	# TODO-92: betray to win — PERSONA-dependent, not blanket behaviour (only when a shared/allied victory
	# is NOT on; otherwise keep the pact and win together). Each diplomatic tactic has its own loyalty:
	# FORTRESS is loyal (breaks only the terminal 1v1 deadlock — win-or-never, never opportunistic),
	# ECONOMY betrays only when clearly dominant, BALANCED is the most willing (lower dominance bar).
	if not bool(state.get("allied_victory", false)):
		var alive: int = 0
		for p in state.get("players_info", []):
			var elim: bool = bool(p.is_eliminated) if (typeof(p) == TYPE_OBJECT) else bool(p.get("is_eliminated", false))
			if not elim:
				alive += 1
		var tactic: int = state.get("tactic", Player.AiTactic.BALANCED)
		# (a) terminal deadlock: only you and this ally remain — you can NEVER win while allied. Every
		# diplomatic persona breaks it (a permanent draw is no persona's goal), so a game always resolves.
		if alive <= 2:
			return "endgame_deadlock"
		# (b) opportunistic betrayal while others still stand — gated by persona:
		#   BALANCED: readily, once moderately ahead (>=1.3x) with <=3 left.
		#   ECONOMY:  pragmatic, only when clearly dominant (>=1.6x) with <=3 left.
		#   FORTRESS: loyal — never betrays opportunistically (only case (a) above).
		if alive <= 3 and partner_str > 0.0:
			if tactic == Player.AiTactic.BALANCED and own_str >= partner_str * ShipTypes.ALLY_BETRAY_LEAD_BALANCED:
				return "endgame_betray"
			if tactic == Player.AiTactic.ECONOMY and own_str >= partner_str * ShipTypes.ALLY_BETRAY_LEAD_ECONOMY:
				return "endgame_betray"
	return ""


## AL-59: Should the AI seek a new alliance this turn?
## True if: no active/terminating alliance, has known enemies, viable partner exists.
## ToDo #142 — is our own power below `bar`? A dominance of -1 means "not known", which must never read
## as "falling behind" — the same shape as the -1 guards on the carried trend values in #120.
static func dom_below(dom: float, bar: float) -> bool:
	return dom >= 0.0 and dom < bar


## AL-59 / ToDo #137 — WHY a pact would pay, from the same figures the prompt argues with.
##
## The old rule was "I hold no pact AND I know an enemy". The second half is permanently true from the
## first scout onward, so it decided nothing. What replaces it is the case FUT-49 §7 makes: an alliance is
## a REALLOCATION OF ATTENTION — it turns a border that ties down garrisons into a safe flank, and it is
## worth what the freed ships are spent on. The three conditions are the ones alliance_pressure() states
## to the model: pressed on two fronts, no unclaimed system left in reach, or below the average power.
##
## ⚠ Parked for a while because the MP scenario failed with it; #140 found the real cause (the server
## dropped every human offer to an AI before any rule ran) and it holds now.
static func _evaluate_alliance_want(state: Dictionary, tactic: int) -> bool:
	if not _can_use_diplomacy(tactic):
		return false
	# Seek a pact only while holding none. Whether the heuristic should pursue further ADMISSIONS is a
	# separate question with its own measurement; this decides why it wants a first pact.
	var pid_w: int = state["player_id"]
	for al in state["alliances"]:
		if str(al.get("status", "")) == "dissolved":
			continue
		if int(al.get("player_a", -1)) == pid_w or int(al.get("player_b", -1)) == pid_w:
			return false
	var t_w: int = state.get("tactic", tactic)
	var sit: Dictionary = AllianceRules.front_situation(state)
	var border: Dictionary = sit["border"]
	if border.is_empty():
		return false   # nobody borders us — a pact would buy nothing
	# ToDo #141 — the same three reasons, weighted by character. Without this a fortress, a merchant and an
	# opportunist all want a pact under identical conditions, which is no character at all. On the LLM side
	# the figures stay identical BECAUSE the model interprets them (§7.13); a heuristic has no interpreter,
	# so the persona has to live in the thresholds or it does not exist.
	var fronts: int = int(sit["fronts"])
	var dom: float = float(sit["dominance"])
	# ToDo #142 — EVERY cause graded, not only the fronts. Before this, "no room left" fired identically
	# for all three and "below average" identically for two of them, so two of the three arguments carried
	# no character at all.
	var free_near: int = int(sit["free_near"])
	match t_w:
		Player.AiTactic.FORTRESS:
			# Defensive: ONE pressed border already justifies buying a safe flank.
			#
			# ⚠ Deliberately its only cause. A first draft also gave it growth-room and dominance clauses,
			# and the test showed them to be dead branches: with a single front it already wants a pact, and
			# `border.is_empty()` above rules out the case where it has none. Grading a cause that can never
			# decide anything is decoration — worse, it reads like differentiation that is not there.
			return fronts >= 1
		Player.AiTactic.ECONOMY:
			# Growth IS its purpose, so it reads the room ANTICIPATING: one star left is already the
			# writing on the wall. Fronts alone never move it; it is pragmatic, not anxious.
			return free_near <= _room_bar(t_w) or dom_below(dom, 1.0)
		_:
			# BALANCED: the two-front problem, the moment growth actually stops, or falling behind.
			# ToDo #151 — `_room_bar`, the same "how much room this persona insists on" the exit rule and
			# the entry filter ask. The two literals here were 1 and 0, i.e. already exactly that value;
			# naming it means a future change to a persona's appetite cannot move one of the three and
			# leave the others behind, which is how the fleet/systems split of #150 came about.
			return fronts >= 2 or free_near <= _room_bar(t_w) or dom_below(dom, 1.0)


## FUT-49 / ToDo #147 — from what size ratio does this persona consider a partner "outgrowing" it?
##
## ⚠ Extracted because ENTRY and EXIT disagreed, and the measurement showed what that costs: over 800
## games with --heuristic-diplomacy, **56 % of pacts were terminated within one turn of signing** and 76 %
## before they could ever pay a shared win (median time to termination: 1 turn). The AI was allying with
## partners its own leaving rule already condemned — the conditions were true at signature and nobody
## looked. Not the #45 oscillation (84 % of pairs formed only once) but worse in its way: a diplomacy that
## undoes itself. Both sides ask this function now.
static func _lead_bar(tactic: int, had_record: bool) -> float:
	# ⚠ ToDo #150 — FORTRESS is 1.5, not infinity. AL-62 self-protection is deliberate and applies to
	# EVERY persona, al69_test asserts it by name ("a partner grown far stronger is dropped by anyone,
	# including FORTRESS — this is defensive, not opportunistic"), and I nearly deleted it because the
	# check that implemented it measured the wrong thing. Loyal is not blind: the fortress does not betray
	# opportunistically, but it does not stay chained to someone who has outgrown it either.
	# ⚠ ToDo #151 — FORTRESS used to `return 1.5` right here, ABOVE the grudge, so a partner with a record
	# of attacking it moved its patience by nothing while the other two dropped theirs. That is not what
	# loyalty means: loyal is "I do not betray opportunistically", not "I ignore what you did to me". A
	# defensive persona has the MOST reason to watch a proven aggressor grow.
	var bar: float = ShipTypes.ALLY_LEAD_BAR_BALANCED
	if tactic == Player.AiTactic.ECONOMY:
		bar = ShipTypes.ALLY_LEAD_BAR_ECONOMY
	elif tactic == Player.AiTactic.FORTRESS:
		bar = ShipTypes.ALLY_LEAD_BAR_FORTRESS
	if had_record:
		# ECONOMY barely flinches (it counts ledgers, not slights), FORTRESS a little less than BALANCED —
		# it is slower to act on anything, but it does not forget.
		var grudge: float = ShipTypes.ALLY_GRUDGE_BALANCED
		if tactic == Player.AiTactic.ECONOMY:
			grudge = ShipTypes.ALLY_GRUDGE_ECONOMY
		elif tactic == Player.AiTactic.FORTRESS:
			grudge = ShipTypes.ALLY_GRUDGE_FORTRESS
		bar = maxf(ShipTypes.ALLY_LEAD_BAR_FLOOR, bar * grudge)
	return bar


## How many systems each visible player holds, from what THIS player can see.
static func _seen_systems(state: Dictionary) -> Dictionary:
	var out: Dictionary = {}
	var pid: int = state["player_id"]
	for k in state.get("known_systems", []):
		var o: int = int(k.get("owner_id", -1)) if k is Dictionary else int(k.owner_id)
		if o >= 0 and o != pid:
			out[o] = int(out.get(o, 0)) + 1
	return out


## FUT-49 / ToDo #149 — would signing with `cand` immediately satisfy one of my own leaving reasons?
##
## ⚠ #147 fixed ONE of them (the size ratio) and the entry stayed inconsistent with the other two. A
## reason to LEAVE a pact is a reason not to SIGN it, and none of these conditions has to arise after the
## signature — they can all be true at the moment it is made.
##
## Returns "" when the candidate is fine, else the reason it would be abandoned for.
## ToDo #151 — the entry asks the EXIT RULE ITSELF, on the board it would create by signing. It used to be
## a hand-maintained mirror of it, and a mirror drifts: the exit grew a persona-graded room threshold
## (#142) the entry hard-coded as 0, and it had two endgame reasons the entry never checked at all — over
## 1000 boards where the AI signed a pact its own rules told it to drop the very next turn.
##
## Building the hypothetical alliance and asking `_terminate_reason` cannot drift, because there is nothing
## left to keep in sync. This is what #147 meant by "one rule, asked by both sides"; it only mirrored the
## first of them.
##
## Returns "" to sign, otherwise the reason not to.
##
## ⚠ ToDo #156 — ABLATION HOOK, measurement only, same vocabulary as the prompt builder's `_ablated()`:
## `WRS_ABLATE=entry_coherence` computes the reason and throws it away, so the AI signs pacts its own exit
## rule condemns. It exists because #151's effect could never be measured: the entry gate for INCOMING
## offers runs in `_evaluate_incoming_offer`, and until #155 the simulator never showed the heuristic an
## incoming offer at all. The run that concluded "coherence buys nothing" was therefore testing half a
## change against a blind opponent. An arm that sees the same boards WITHOUT the gate is the only way to
## separate the rule from the situation.
static func _would_leave_at_once(state: Dictionary, cand: int, tactic: int) -> String:
	var hypothetical: Dictionary = state.duplicate()
	hypothetical["tactic"] = tactic
	var als: Array = (state.get("alliances", []) as Array).duplicate()
	als.append({"id": "hypothetical", "player_a": state["player_id"], "player_b": cand,
		"status": "active", "formed_turn": int(state.get("current_turn", 0))})
	hypothetical["alliances"] = als
	var reason: String = _terminate_reason(hypothetical, cand, true)
	if reason != "" and _ablated("entry_coherence"):
		return ""      # computed, then deliberately discarded — see the note above
	return reason


## Mirrors LlmPromptBuilder._ablated(); one env var, comma-separated, so a run's manifest records exactly
## what was switched off.
static func _ablated(what: String) -> bool:
	return what in OS.get_environment("WRS_ABLATE").split(",", false)


## ToDo #141 — who wins a tie, by character. FORTRESS already scores on strength, so among equals it
## takes the wider border; the others prefer the weaker partner (cheaper, and less likely to outgrow them).
static func _tie_better(tactic: int, cand: float, best: float) -> bool:
	if tactic == Player.AiTactic.FORTRESS:
		return cand > best
	return cand < best


## AL-60: Choose the best alliance partner.
## Scores candidates by number of AI enemies they are NOT (shared threat);
## ties broken by highest known strength (stronger partner = more useful).
## Returns partner player_id, or -1 if none found.
static func _choose_alliance_partner(state: Dictionary, tactic: int) -> int:
	var pid: int = state["player_id"]
	var known_enemies: Array = _get_known_enemies_filtered(state)
	var ally_ids: Array = _get_ally_ids(pid, state["alliances"])
	var cooldowns: Dictionary = state["new_ai_state"].get("alliance_cooldowns", {})
	var best_id: int = -1
	var best_score: int = -1
	var best_str: float = 1e30
	# ToDo #137 — the engine's OWN rule decides legality, not a private copy of half of it. The old filter
	# knew about direct partners and cooldowns but not about blocs reached through a chain (#45's shape),
	# mergers (#131), a bloc under notice (3'c) or the total-bloc bar without shared victory (#135). Every
	# one of those produced a proposal the engine logs as `negotiation_blocked` and drops.
	var active_ids: Array = []
	for k in range(state["players_info"].size()):
		var pk = state["players_info"][k]
		var elim_k: bool = bool(pk.is_eliminated) if (typeof(pk) == TYPE_OBJECT) else bool(pk.get("is_eliminated", false))
		if not elim_k:
			active_ids.append(k)
	var rs = state.get("ruleset")
	var blocs_on: bool = true if rs == null else bool(rs.blocs)
	var sit: Dictionary = AllianceRules.front_situation(state)
	var border: Dictionary = sit["border"]
	# ToDo #151/#152 — `attackers`, `seen` and `mine_count` used to be gathered here for the hand-written
	# entry mirror. It delegates to the termination rule now, which reads them from `state` itself.
	var t_p: int = state.get("tactic", tactic)
	for i in range(state["players_info"].size()):
		var p = state["players_info"][i]
		if p.is_eliminated or i == pid:
			continue
		if cooldowns.has(i) and (cooldowns[i] as int) > state["current_turn"]:
			continue
		# ⚠ ToDo #137 — this used to read `if i in known_enemies`, and `_get_known_enemies_filtered`
		# returns EVERY scouted player. The heuristic could therefore only ever propose to someone it had
		# never seen: an ally chosen blind, about whom `frees` is 0 by construction. That is the exact
		# opposite of the rule the LLM side follows, where a pact requires a scouted rival precisely so it
		# rests on information. The intent behind the line was "do not ally with someone hostile", and the
		# honest signal for that is who actually ATTACKED us — attacker_history, fed by the combat reports.
		if _is_current_aggressor(state, i):
			continue
		if not AllianceRules.may_negotiate(pid, i, state["alliances"], active_ids, blocs_on,
				bool(state.get("allied_victory", false))):
			continue
		# ⚠ ToDo #147/#149 — do not sign what you would leave next turn, for ANY of the leaving reasons.
		if not _would_leave_at_once(state, i, t_p).is_empty():
			continue
		# ToDo #137 — what the pact actually BUYS: how many of MY systems this player's border ties down.
		# That is the freed-attention argument (#110), and it is what the LLM sees as `freesN`. The old
		# score counted shared enemies and broke ties by the partner's STRENGTH — close to the opposite of
		# what FUT-49 §7 concludes ("ally with the neighbour whose territory you do NOT want").
		var frees: int = (border[i] as Dictionary).size() if border.has(i) else 0
		var score := frees * 10
		for eid in known_enemies:
			if eid != i:
				score += 1
		# ⚠ ToDo #149 — a "prefer the non-larger candidate" rule stood here and was REMOVED: the
		# counter-check could not make it decide anything. The hard bar (_would_leave_at_once) already
		# excludes a partner past the leaving threshold, and the tie-break below already prefers the weaker
		# of two equals — between them there is no case left for it, short of a contrived one. Same reason
		# the dead FORTRESS branches went in #142: a rule that never decides is not differentiation, it
		# only reads like it.
		var cand_str: float = _compute_known_strength(state, i)
		# ToDo #141 — WHICH neighbour, by character. `tactic` was a parameter this function never read, so
		# every persona picked the same partner.
		#   FORTRESS: the STRONGEST neighbour — a powerful ally is the better shield, and shielding is the
		#             whole point for it. Border width only breaks ties.
		#   ECONOMY:  the widest border it can close, and among equals the WEAKER partner: cheaper, and less
		#             likely to outgrow it into the thing it would have to beat.
		#   BALANCED: widest border, weaker partner on ties — the plain freed-attention reading.
		if t_p == Player.AiTactic.FORTRESS:
			score = int(cand_str) * 10 + frees
		if score > best_score or (score == best_score and _tie_better(t_p, cand_str, best_str)) \
				or best_id < 0:
			best_score = score
			best_str = cand_str
			best_id = i
	return best_id


## AL-59–AL-68: Compute diplomacy actions for this turn.
## Phase B: respond to incoming negotiations (approve / cancel).
## Phase C: terminate unfavourable alliances; initiate new negotiations.
static func _compute_diplomacy_actions(state: Dictionary, tactic: int) -> Array:
	if not _can_use_diplomacy(tactic):
		return []
	var pid: int = state["player_id"]
	var actions: Array = []

	# Phase B: respond to open negotiations where it is our turn to reply
	for neg in state["negotiations"]:
		var pa: int = neg.get("player_a", -1)
		var pb: int = neg.get("player_b", -1)
		if pa != pid and pb != pid:
			continue
		var partner_id: int = pb if pa == pid else pa
		var approved_by: Array = neg.get("approved_by", [])
		# Skip if we already approved (or cancelled implies it's gone)
		if pid in approved_by:
			continue
		# Skip if we were the last to modify — we're waiting for the partner's reply.
		#
		# ⚠ ToDo #137 — but NOT once the partner has answered by approving. An alliance needs both parties
		# in `approved_by` and the proposer is not auto-approved, so "wait for their reply" turned into
		# waiting for ever: the AI proposed, the partner approved, and the AI kept skipping its own
		# negotiation because it was still the last to modify it. The pact never formed.
		#
		# This never surfaced while the partner filter excluded every scouted player — the heuristic
		# practically never proposed, so the deadlock had nothing to happen to. Enabling proposals is what
		# exposed it, which is the ordinary way a latent bug becomes a real one.
		var last_mod: int = neg.get("last_modified_by", -1)
		if last_mod == pid and not (partner_id in approved_by):
			continue
		# It's the partner's proposal (or partner just modified terms): evaluate
		var neg_id: String = neg.get("negotiation_id", "")
		var refusal: String = _offer_refusal_reason(state, tactic, partner_id, neg)
		if refusal.is_empty():
			actions.append({"type": "approve", "negotiation_id": neg_id})
		elif refusal == "term_too_long" and not _ablated("counter_offer") \
				and not _has_countered(state, neg_id):
			# ToDo #178 / AL-100 — GEGENANGEBOT statt Abbruch. Bis hierher konnte die Heuristik auf ein
			# Angebot nur mit `approve` oder `cancel` antworten; ein Gegenvorschlag existierte nicht, und
			# damit war "verhandeln" das Ausfuellen von Feldern durch EINE Seite. Gemessen: 585 Updates
			# auf 24 982 Verhandlungen (2,3 %).
			#
			# Nur `term_too_long`, und nur als ANTWORT: die Schleife oben laesst diesen Zweig ohnehin nur
			# zu, wenn `last_modified_by != pid` (oder der Partner schon zugestimmt hat). Wer zuletzt bot,
			# muss warten — das ist die Bedingung, die #143s Ping-Pong ausschloss, und sie bleibt.
			#
			# ⚠ Die Zahl, die wir gegenbieten, ist DIESELBE, die wir selbst vorgeschlagen haetten
			# (`proposed_contract`) — kein neuer Regelsatz, keine zweite Wahrheit ueber die eigene Lage.
			var counter: Dictionary = AllianceRules.proposed_contract(
				state.get("owned_systems", []).size(), _estimated_systems_of(state, partner_id))
			# FUT-49 §4 (AL-107) — hier zahlt sich die Sicht aus, und zwar in EINER Sprosse. Wer mir
			# laufende Einsicht bietet, bekommt von mir statt der kuerzesten die mittlere Laufzeit
			# angeboten. Das ist der Preis als WECHSELKURS statt als Freibrief: der Schwache setzt seine
			# 40 Runden nicht durch, bekommt aber mehr als ohne Gegenleistung.
			#
			# ⚠ Bewusst im Gegenangebot und nicht in der Annahme: ein Gegenangebot ersetzt hier eine
			# ABSAGE und erzeugt damit Pakte (#187: 698 -> 913); die Annahme aufzuweichen ersetzte eine
			# Zusage und kostete sie.
			var cterms: Dictionary = neg.get("terms", {})
			var c_is_a: bool = int(neg.get("player_a", -1)) == pid
			var c_sight: int = int(cterms.get("telemetry_a" if not c_is_a else "telemetry_b",
				ShipTypes.TELEMETRY_LEGACY))
			var c_term: int = int(counter["term_rounds"])
			if not _ablated("telemetry_price") and c_sight >= ShipTypes.TELEMETRY_LIVE \
					and c_term == ShipTypes.ALLIANCE_TERM_SHORT:
				c_term = ShipTypes.ALLIANCE_TERM_MID
			var cin: Dictionary = _telemetry_inputs(state, partner_id)
			var ctel: Dictionary = AllianceRules.proposed_telemetry(
				state.get("owned_systems", []).size(), _estimated_systems_of(state, partner_id),
				float(cin["ignorance"]), bool(cin["exposed"]))
			actions.append({"type": "negotiate", "partner_id": partner_id,
				"notice_rounds": int(counter["notice_rounds"]),
				"term_rounds": c_term,
				"telemetry_grant": int(ctel["grant"]),
				"telemetry_demand": int(ctel["demand"])})
			_mark_countered(state, neg_id)
		else:
			actions.append({"type": "cancel", "negotiation_id": neg_id, "reason": refusal})

	# Phase C: evaluate existing alliances for termination (AL-62/AL-63)
	var cooldowns: Dictionary = state["new_ai_state"].get("alliance_cooldowns", {})
	for al in state["alliances"]:
		if al.get("status", "") != "active":
			continue
		var al_pa: int = al.get("player_a", -1)
		var al_pb: int = al.get("player_b", -1)
		if al_pa != pid and al_pb != pid:
			continue
		var al_partner: int = al_pb if al_pa == pid else al_pa
		# ToDo #159 — the REASON travels with the action. It was computed here and thrown away: the log
		# recorded that a pact ended and never why, so "43 % die within one turn" could be measured but not
		# explained. Same shape as the ledger #154 closed, one field further in.
		var t_reason: String = _terminate_reason(state, al_partner)
		if t_reason != "":
			actions.append({"type": "terminate", "alliance_id": al.get("id", ""), "reason": t_reason})
			# ⚠ ToDo #167 — AL-63 is recorded when the pact DIES, in the engine's cascade, not here at
			# the decision. The note that used to stand here ("simulation_runner calls
			# _apply_diplomacy_actions for LLM players ONLY") has been out of date since #143 gave the
			# simulator `--heuristic-diplomacy`, which routes this branch through the same function.
			# `WRS_ABLATE=cooldown_from_notice` restores the old timing for the measurement.
			if _ablated("cooldown_from_notice"):
				cooldowns[al_partner] = state["current_turn"] + ShipTypes.ALLIANCE_COOLDOWN_TURNS
				state["new_ai_state"]["alliance_cooldowns"] = cooldowns

	# Phase C: initiate new alliance if conditions are met (AL-59/AL-60).
	#
	# ⚠ ToDo #143 — no proposal while ANY negotiation of ours is open, not just one WE last touched. The
	# old guard only blocked re-proposing when `last_modified_by == pid`, so two AIs that both wanted each
	# other ping-ponged for ever: A proposes, B proposes back (which counts as an UPDATE and clears
	# `approved_by`), A proposes again, and the pact never completes. The first real run with
	# --heuristic-diplomacy showed it plainly — 290 approvals, 247 updates, and ZERO alliances formed.
	# Finish what you started before starting another.
	var has_pending_outgoing: bool = false
	for neg in state["negotiations"]:
		var np_pa: int = neg.get("player_a", -1)
		var np_pb: int = neg.get("player_b", -1)
		if np_pa == pid or np_pb == pid:
			has_pending_outgoing = true
			break
	if not has_pending_outgoing and _evaluate_alliance_want(state, tactic):
		var target_id: int = _choose_alliance_partner(state, tactic)
		if target_id >= 0:
			# FUT-49 Stufe 4 (AL-95) — the offer states its own contract numbers instead of letting the
			# apply path fill in a constant. Both branches used to send `notice_rounds = 5` and no term at
			# all, which is precisely why §3.1 called `notice_rounds` a fully-built term that was never a
			# negotiation: a value one side never varies cannot be haggled over.
			# `WRS_ABLATE=varied_terms` sends the middle rung for both, isolating this half from AL-94's.
			var contract: Dictionary = AllianceRules.proposed_contract(
				state.get("owned_systems", []).size(), _estimated_systems_of(state, target_id)) \
				if not _ablated("varied_terms") else {
					"notice_rounds": ShipTypes.ALLIANCE_NOTICE_MID,
					"term_rounds": ShipTypes.ALLIANCE_TERM_MID}
			# FUT-49 Stufe 5 — die Telemetriestufen gehoeren an DASSELBE Angebot. Waeren sie ein
			# Folgeschritt, boete die Heuristik einen Pakt an, dessen Sichtbedingungen erst jemand
			# anders setzt — und §9s Sorge waere wahr, Diplomatie wuerde ein LLM-only-Feature.
			var tin: Dictionary = _telemetry_inputs(state, target_id)
			var tel: Dictionary = AllianceRules.proposed_telemetry(
				state.get("owned_systems", []).size(), _estimated_systems_of(state, target_id),
				float(tin["ignorance"]), bool(tin["exposed"]))
			actions.append({"type": "negotiate", "partner_id": target_id,
				"notice_rounds": int(contract["notice_rounds"]),
				"term_rounds": int(contract["term_rounds"]),
				# ⚠ Richtung: `grant` ist, was ICH dem Partner gebe, `demand` was ich von ihm will.
				# Die Apply-Seite legt sie als telemetry_a/_b ab, je nachdem wer A ist.
				"telemetry_grant": int(tel["grant"]),
				"telemetry_demand": int(tel["demand"])})

	return actions



## ToDo #178 — hat DIESER Spieler in DIESER Verhandlung schon einmal gegengeboten?
##
## ⚠ Der Merker liegt im `ai_state`, NICHT an der Verhandlung. Ein Feld dort haette Speicherformat und
## MP-Protokoll beruehrt, fuer eine reine KI-Begrenzung ein zu grosser Eingriff — und es haette einen
## zweiten Schreiber gebraucht (main.gd fuehrt seine eigene Kopie der Verhandlungslogik).
##
## ⚠ Schluessel ist die negotiation_id, ein STRING. Nach einem JSON-Round-Trip bleiben Strings Strings,
## anders als int-Schluessel (SV-27) — genau deshalb ist die id hier der richtige Schluessel.
static func _has_countered(state: Dictionary, neg_id: String) -> bool:
	return (state["new_ai_state"].get("countered_negs", {}) as Dictionary).has(neg_id)


static func _mark_countered(state: Dictionary, neg_id: String) -> void:
	var seen: Dictionary = state["new_ai_state"].get("countered_negs", {})
	seen[neg_id] = int(state.get("current_turn", 0))
	state["new_ai_state"]["countered_negs"] = seen

## D1: Gift fleet orders — send fighters to allied systems with low garrison.
## Only FORTRESS / ECONOMY / BALANCED tactics; at most one gift per turn.
## Relies on AL-49 arrival logic: fleets sent to allied systems land as garrison.
static func _add_gift_fleet_orders(state: Dictionary, fleet_orders: Array) -> void:
	if not _can_use_diplomacy(state["tactic"]):
		return
	var pid: int = state["player_id"]
	var ally_ids: Array = _get_ally_ids(pid, state["alliances"])
	if ally_ids.is_empty():
		return

	# Find the ally system most in need of help
	var best_target_id: int = -1
	var best_target_pos: Vector2 = Vector2.ZERO
	var best_garrison: int = GIFT_GARRISON_THRESHOLD  # Only help if strictly below threshold

	for entry in state["known_systems"]:
		var oid: int = entry.get("owner_id", -1)
		if not (oid in ally_ids):
			continue
		var f = entry.get("fighter_count", "?")
		if not (f is int):
			continue
		var fi: int = f as int
		if fi >= best_garrison:
			continue
		# Skip if we already have an order targeting this system this turn
		var tid: int = entry.get("system_id", -1)
		var already_queued: bool = false
		for order in fleet_orders:
			if order.get("target_id", -1) == tid:
				already_queued = true
				break
		if already_queued:
			continue
		best_garrison = fi
		best_target_id = tid
		best_target_pos = entry.get("position", Vector2.ZERO)

	if best_target_id < 0:
		return

	# Find nearest owned source system with surplus fighters
	var best_src_id: int = -1
	var best_dist: float = INF
	for sys in state["owned_systems"]:
		if sys.fighter_count < GIFT_SURPLUS_MIN:
			continue
		var dist: float = sys.position.distance_to(best_target_pos)
		if dist < best_dist:
			best_dist = dist
			best_src_id = sys.system_id

	if best_src_id >= 0:
		fleet_orders.append({
			"source_id": best_src_id,
			"target_id": best_target_id,
			"fighters": GIFT_AMOUNT,
			"bombers": 0,
			"subtype": "gift",
		})
