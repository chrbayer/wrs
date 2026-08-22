class_name GameLogger
extends RefCounted

## Shared game-logging component for SP, MP, and headless simulator (FUT-32).
## Accumulates game events during play and serialises them as a JSONL record at game end.
##
## Log levels:
##   RESULT  (0) — header + winner/turns only (minimal)
##   SUMMARY (1) — + per-turn snapshots
##   FULL    (2) — + detailed events (combat, fleet_sent, patrol, intercept,
##                   rebellion, eliminated, production, station_placed/destroyed)

const LOG_RESULT  := 0
const LOG_SUMMARY := 1
const LOG_FULL    := 2

var enabled: bool = false
var log_level: int = LOG_FULL

var _header: Dictionary = {}
var _events: Array = []
var _per_turn: Array = []

# FUT-33: per-turn accumulators (reset in end_turn)
var _turn_bat_kills: Array = []       # battery fighter+bomber kills per player (as defender)
var _turn_shield_crossings: Array = [] # shield crossing count per player (as fleet owner)
var _turn_shields_destroyed: Array = [] # fleets fully destroyed by shields per player (as fleet owner)


# ── Lifecycle ────────────────────────────────────────────────────────────────

## Call immediately after universe generation, before the first turn.
## p_player_infos: Array of {id, name, is_ai, tactic_int}
func start_game(p_seed: int, p_source: String, p_player_infos: Array,
		p_map_size: String, p_system_count: int) -> void:
	if not enabled:
		return
	_events.clear()
	_per_turn.clear()
	var ts := Time.get_datetime_string_from_system(false, false).replace(" ", "T")
	_header = {
		"source": p_source,
		"game_id": "%s_%d" % [ts, p_seed & 0xFFFFFF],
		"seed": p_seed,
		"player_count": p_player_infos.size(),
		"players": p_player_infos.duplicate(true),
		"map_size": p_map_size,
		"system_count": p_system_count,
	}


## Snapshot per-turn aggregate state.  Call after processing each full round
## (i.e. after _process_turn_end, before incrementing current_turn in the
## caller, or pass the already-incremented turn number — just be consistent).
## game: the main.gd Node.
func end_turn(turn: int, game: Node) -> void:
	if not enabled or log_level < LOG_SUMMARY:
		return
	var n: int = game.player_count
	# Ensure accumulators are sized correctly (may be uninitialised first turn)
	if _turn_bat_kills.size() != n:
		_turn_bat_kills = _int_array(n)
	if _turn_shield_crossings.size() != n:
		_turn_shield_crossings = _int_array(n)
	if _turn_shields_destroyed.size() != n:
		_turn_shields_destroyed = _int_array(n)
	var sys_counts  := _int_array(n)
	var fighters    := _int_array(n)
	var bombers     := _int_array(n)
	var batteries   := _int_array(n)
	var shields     := _int_array(n)
	var stations_c  := _int_array(n)
	for sys in game.systems:
		var oid: int = sys.owner_id
		if oid >= 0 and oid < n:
			sys_counts[oid] += 1
			fighters[oid]   += sys.fighter_count
			bombers[oid]    += sys.bomber_count
			batteries[oid]  += sys.battery_count
	for line in game.shield_lines:
		var owner_a: int = _system_owner(game, line["system_a"])
		if owner_a >= 0 and owner_a < n:
			shields[owner_a] += 1
	for st in game.stations:
		if st["operative"]:
			var oid: int = st["owner_id"]
			if oid >= 0 and oid < n:
				stations_c[oid] += 1
				fighters[oid]   += st["fighter_count"]
				bombers[oid]    += st["bomber_count"]
	var phases := []
	for pid in range(n):
		phases.append(game.players[pid].ai_state.get("phase", "?"))
	_per_turn.append({
		"turn": turn,
		"systems": sys_counts,
		"fighters": fighters,
		"bombers": bombers,
		"batteries": batteries,
		"shield_lines": shields,
		"stations": stations_c,
		"phases": phases,
		"battery_kills_this_turn": _turn_bat_kills.duplicate(),
		"shield_crossings_this_turn": _turn_shield_crossings.duplicate(),
		"fleets_destroyed_by_shields": _turn_shields_destroyed.duplicate(),
	})
	# Reset accumulators for next turn
	_turn_bat_kills = _int_array(n)
	_turn_shield_crossings = _int_array(n)
	_turn_shields_destroyed = _int_array(n)


# ── Event logging ─────────────────────────────────────────────────────────────

## Log a combat stage from the report_data dict built in _process_turn_end.
## Works for both regular combat (is_rebellion=false) and rebellions (is_rebellion=true).
func log_combat_stage(report: Dictionary, turn: int) -> void:
	if not enabled or log_level < LOG_FULL:
		return
	if report.get("is_rebellion", false):
		_events.append({
			"type": "rebellion",
			"turn": turn,
			"system": report["system_id"],
			"player": _name_to_id(report["defender_name"]),
			"garrison_fighters": report["defender_fighters"],
			"garrison_bombers": report["defender_bombers"],
			"rebel_fighters": report["attacker_fighters"],
			"rebels_won": report["winner_name"] == "Rebels",
			"fighters_remaining": report["remaining_fighters"],
		})
	else:
		var defender_id: int = report["defender_id"]
		var bat_kills: int = report.get("bat_f_kills", 0) + report.get("bat_b_kills", 0)
		# Accumulate battery kills against defender
		if defender_id >= 0 and defender_id < _turn_bat_kills.size():
			_turn_bat_kills[defender_id] += bat_kills
		_events.append({
			"type": "combat",
			"turn": turn,
			"system": report["system_id"],
			"attacker": report["attacker_id"],
			"defender": defender_id,
			"atk_fighters": report["attacker_fighters"],
			"atk_bombers": report["attacker_bombers"],
			"def_fighters": report["defender_fighters"],
			"def_bombers": report["defender_bombers"],
			"atk_f_losses": report.get("attacker_fighter_losses", 0),
			"atk_b_losses": report.get("attacker_bomber_losses", 0),
			"def_f_losses": report.get("defender_fighter_losses", 0),
			"def_b_losses": report.get("defender_bomber_losses", 0),
			"bat_before": report.get("batteries_before", 0),
			"bat_after": report.get("batteries_after", 0),
			"bat_f_kills": report.get("battery_fighter_kills", 0),
			"bat_b_kills": report.get("battery_bomber_kills", 0),
			"bat_losses": report.get("battery_losses", 0),
			"eff_bat": report.get("eff_batteries", 0),
			"atk_morale": report.get("attacker_fighter_morale", 1.0),
			"prod_dmg": report.get("production_damage", 0),
			"conquest_prod_loss": report.get("conquest_production_loss", 0),
			"combat_rounds": report.get("combat_rounds", 0),
			"production_rate": report.get("production_rate", 0),
			"captured": report.get("ownership_changed", report.get("conquest_occurred", false)),
		})


## Log a human or AI fleet dispatch.
## subtype: "" = normal send, "patrol" = patrol fleet, "intercept" = intercept fleet
func log_fleet_sent(turn: int, player_id: int, is_ai: bool,
		from_id: int, to_id: int,
		fighters: int, bombers: int,
		target_owner: int, target_fighters: int,
		subtype: String = "", travel_turns: int = -1) -> void:
	if not enabled or log_level < LOG_FULL:
		return
	var ev := {
		"type": "fleet_sent",
		"turn": turn,
		"player": player_id,
		"is_ai": is_ai,
		"from": from_id,
		"to": to_id,
		"fighters": fighters,
		"bombers": bombers,
		"target_owner": target_owner,
		"target_fighters": target_fighters,
	}
	if subtype != "":
		ev["subtype"] = subtype
	if travel_turns >= 0:
		ev["travel_turns"] = travel_turns
	_events.append(ev)


## Log a player-initiated production mode change.
## mode_int: StarSystem.ProductionMode value (0=fighters,1=bombers,2=upgrade,3=battery,4=shield)
func log_production_change(turn: int, player_id: int, is_ai: bool,
		system_id: int, mode_int: int) -> void:
	if not enabled or log_level < LOG_FULL:
		return
	_events.append({
		"type": "production",
		"turn": turn,
		"player": player_id,
		"is_ai": is_ai,
		"system": system_id,
		"mode": mode_int,
	})


## Log a station being placed or destroyed.
## event_type: "placed" or "destroyed"
func log_station_event(turn: int, player_id: int, event_type: String,
		station_id: int) -> void:
	if not enabled or log_level < LOG_FULL:
		return
	_events.append({
		"type": "station_" + event_type,
		"turn": turn,
		"player": player_id,
		"station_id": station_id,
	})


## Log a fleet crossing a shield line (FUT-33).
## effect: Dictionary from Combat.calculate_shield_effect.
## f_after / b_after: fleet ships after applying losses.
func log_shield_crossing(turn: int, fleet_owner: int,
		line_sys_a: int, line_sys_b: int, line_owner: int,
		bat_a: int, bat_b: int, effect: Dictionary,
		f_before: int, b_before: int,
		f_after: int, b_after: int,
		is_intercept: bool) -> void:
	if not enabled or log_level < LOG_FULL:
		return
	# Accumulate crossing and destruction counts for fleet owner
	if fleet_owner >= 0 and fleet_owner < _turn_shield_crossings.size():
		_turn_shield_crossings[fleet_owner] += 1
		if f_after <= 0 and b_after <= 0:
			_turn_shields_destroyed[fleet_owner] += 1
	_events.append({
		"type": "shield_crossing",
		"turn": turn,
		"fleet_owner": fleet_owner,
		"line_owner": line_owner,
		"system_a": line_sys_a,
		"system_b": line_sys_b,
		"bat_a": bat_a,
		"bat_b": bat_b,
		"density": effect.get("density", 0.0),
		"blockade_value": effect.get("blockade_value", 0.0),
		"f_losses": f_before - f_after,
		"b_losses": b_before - b_after,
		"fighter_blocked": effect.get("fighter_blocked", false),
		"bomber_blocked": effect.get("bomber_blocked", false),
		"fleet_destroyed": f_after <= 0 and b_after <= 0,
		"is_intercept": is_intercept,
	})


## Log a shield line breaking (FUT-33).
## reason: "battery_loss" | "ownership_changed"
func log_shield_break(turn: int, owner: int,
		system_a: int, system_b: int, reason: String) -> void:
	if not enabled or log_level < LOG_FULL:
		return
	_events.append({
		"type": "shield_break",
		"turn": turn,
		"owner": owner,
		"system_a": system_a,
		"system_b": system_b,
		"reason": reason,
	})


## Log a marauder raid spawning (FUT-34).
## universe_fighters: total fighters+bombers in the universe at spawn time (basis for raid size).
func log_marauder_spawned(turn: int, target_system: int, target_owner: int,
		fighters: int, universe_fighters: int, spawn_pos: Vector2) -> void:
	if not enabled or log_level < LOG_FULL:
		return
	_events.append({
		"type": "marauder_spawned",
		"turn": turn,
		"target_system": target_system,
		"target_owner": target_owner,
		"fighters": fighters,
		"universe_fighters": universe_fighters,
		"spawn_x": spawn_pos.x,
		"spawn_y": spawn_pos.y,
	})


## Log a marauder system abandonment (FUT-34): marauders left after MARAUDER_HOLD_TURNS.
func log_marauder_abandoned(turn: int, system_id: int, turns_held: int) -> void:
	if not enabled or log_level < LOG_FULL:
		return
	_events.append({
		"type": "marauder_abandoned",
		"turn": turn,
		"system_id": system_id,
		"turns_held": turns_held,
	})


## Log a fleet raid (FUT-42): one-round hit-and-run, survivors retreat. Counts actual raids resolved.
func log_raid_attack(turn: int, attacker_id: int, target_system: int, target_owner: int,
		def_losses: int, att_losses: int, batteries_destroyed: int, production_damage: int,
		survivors: int) -> void:
	if not enabled or log_level < LOG_FULL:
		return
	_events.append({
		"type": "raid_attack",
		"turn": turn,
		"attacker_id": attacker_id,
		"target_system": target_system,
		"target_owner": target_owner,
		"def_losses": def_losses,
		"att_losses": att_losses,
		"batteries_destroyed": batteries_destroyed,
		"production_damage": production_damage,
		"survivors": survivors,
	})


## Log an immediate contested bounty (25% on PvP conquest, FUT-35).
func log_contested_conquest_bounty(turn: int, system_id: int, winner_id: int, fighters: int, bombers: int) -> void:
	if not enabled or log_level < LOG_FULL:
		return
	_events.append({
		"type": "contested_conquest_bounty",
		"turn": turn,
		"system": system_id,
		"winner": winner_id,
		"fighters": fighters,
		"bombers": bombers,
	})


## Log a full rotation bounty awarded at rotation time (FUT-35).
func log_contested_rotation_bounty(turn: int, system_id: int, winner_id: int, bounty: Dictionary) -> void:
	if not enabled or log_level < LOG_FULL:
		return
	_events.append({
		"type": "contested_rotation_bounty",
		"turn": turn,
		"system": system_id,
		"winner": winner_id,
		"fighters": bounty.get("fighters", 0),
		"bombers": bounty.get("bombers", 0),
		"batteries": bounty.get("batteries", 0),
		"double_prod_turns": bounty.get("double_prod_turns", 0),
	})


## Log a contested system rotation (FUT-35).
func log_contested_rotation(turn: int, removed_id: int, added_id: int, new_ids: Array) -> void:
	if not enabled or log_level < LOG_FULL:
		return
	_events.append({
		"type": "contested_rotation",
		"turn": turn,
		"removed": removed_id,
		"added": added_id,
		"contested_ids": new_ids.duplicate(),
	})


## Log player elimination.  by_player = -1 if rebels / unknown.
func log_eliminated(turn: int, player_id: int, by_player: int) -> void:
	if not enabled or log_level < LOG_FULL:
		return
	_events.append({
		"type": "eliminated",
		"turn": turn,
		"player": player_id,
		"by_player": by_player,
	})


## Log an alliance lifecycle event.
## event: "negotiation_started" | "negotiation_updated" | "approved" | "cancelled" |
##        "negotiation_expired" | "negotiation_obsolete" | "negotiation_dropped" |
##        "formed" | "formation_failed" | "terminate_initiated" | "dissolved"
##
## ⚠ ToDo #154 — every `negotiation_started` must be followed by exactly ONE terminal event:
## formed | cancelled | negotiation_expired | negotiation_obsolete | negotiation_dropped |
## formation_failed. Until this was true, 87 % of all negotiations simply stopped appearing (8589 of
## 9890 in one run) — expiry filtered the list without a word, and cancelling a group logged the one
## pair the player clicked while its siblings vanished. The consequence was not cosmetic: #153 could
## only measure who BLOCKS an admission, never whether admissions conclude, which is the actual
## question. Asserted by `run_checks.sh nledger`.
## negotiation_id / alliance_id: include only if relevant (pass "" otherwise).
func log_alliance_event(turn: int, event: String,
		player_a: int, player_b: int,
		negotiation_id: String = "", alliance_id: String = "", reason: String = "",
		extra: Dictionary = {}) -> void:
	if not enabled or log_level < LOG_FULL:
		return
	var ev := {
		"type": "alliance_event",
		"turn": turn,
		"event": event,
		"player_a": player_a,
		"player_b": player_b,
		"reason": reason,
	}
	# FUT-49 Stufe 5 — ein Term, den das Log nicht traegt, ist nicht messbar, und dann laesst er sich
	# auch nicht abstimmen. Bei `formed` reisen die beiden Telemetriestufen mit.
	for k in extra:
		ev[k] = extra[k]
	if negotiation_id != "":
		ev["negotiation_id"] = negotiation_id
	if alliance_id != "":
		ev["alliance_id"] = alliance_id
	_events.append(ev)


# ── Finalisation ─────────────────────────────────────────────────────────────

## Assemble the complete game dictionary.  Call from _show_game_over.
## game: the main.gd Node (used to collect final state).
func finish_game(winner_id: int, turns: int, game: Node, ally_id: int = -1) -> Dictionary:
	if not enabled:
		return {}
	var n: int = game.player_count
	var final_systems  := _int_array(n)
	var final_fighters := _int_array(n)
	for sys in game.systems:
		var oid: int = sys.owner_id
		if oid >= 0 and oid < n:
			final_systems[oid] += 1
			final_fighters[oid] += sys.fighter_count + sys.bomber_count

	# Derive elimination_turns from events (or -1 = still alive)
	var elim_turns := []
	for i in range(n):
		elim_turns.append(-1)
	for ev in _events:
		if ev["type"] == "eliminated":
			var pid: int = ev["player"]
			if pid >= 0 and pid < n and elim_turns[pid] == -1:
				elim_turns[pid] = ev["turn"]

	var winner_tactic: String = ""
	if winner_id >= 0 and winner_id < game.players.size():
		winner_tactic = Player.TACTIC_NAMES.get(game.players[winner_id].ai_tactic, "")

	var d: Dictionary = _header.duplicate(true)
	d["winner"] = winner_id
	d["winner_tactic"] = winner_tactic
	d["co_winner"] = ally_id          # FUT-44: allied (shared) victory partner, or -1
	d["winner_shared"] = ally_id >= 0
	d["turns"] = turns
	d["elimination_turns"] = elim_turns
	d["final_systems"] = final_systems
	d["final_fighters"] = final_fighters
	if log_level >= LOG_SUMMARY:
		d["per_turn"] = _per_turn.duplicate(true)
	if log_level >= LOG_FULL:
		d["events"] = _events.duplicate(true)
	return d


## Write a single game dict as one JSONL line to the given file path.
## File is opened in append mode so multiple games can share one file.
static func write_game(path: String, game_dict: Dictionary) -> void:
	var file := FileAccess.open(path, FileAccess.READ_WRITE)
	if file == null:
		file = FileAccess.open(path, FileAccess.WRITE)
	else:
		file.seek_end()
	if file == null:
		push_error("GameLogger: cannot open '%s' for writing" % path)
		return
	file.store_line(JSON.stringify(game_dict))
	file.close()


## Convenience: finish_game + write_game in one call.
func finish_and_write(winner_id: int, turns: int, game: Node, path: String, ally_id: int = -1) -> Dictionary:
	var d := finish_game(winner_id, turns, game, ally_id)
	if not d.is_empty():
		write_game(path, d)
	return d


# ── Helpers ──────────────────────────────────────────────────────────────────

## Parse --log-level from CLI user args.
## Returns GameLogger.LOG_RESULT/SUMMARY/FULL, or -1 if "off" or arg absent.
## Pass default_level = LOG_FULL for the simulator (enabled by default).
static func parse_cli_log_level(default_level: int = -1) -> int:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--log-level="):
			var val := arg.split("=", true, 1)[1].strip_edges().to_lower()
			if val == "off":
				return -1
			elif val == "result":
				return LOG_RESULT
			elif val == "summary":
				return LOG_SUMMARY
			elif val == "full":
				return LOG_FULL
	return default_level


## Build tactic string from Player.AiTactic int.
static func tactic_name(tactic: int) -> String:
	return Player.TACTIC_NAMES.get(tactic, "")


static func _int_array(n: int) -> Array:
	var a := []
	a.resize(n)
	a.fill(0)
	return a


## Return the owner_id of the system with the given id, or -1.
static func _system_owner(game: Node, system_id: int) -> int:
	for sys in game.systems:
		if sys.system_id == system_id:
			return sys.owner_id
	return -1


## Attempt to map a defender_name back to a player id (-1 if unknown/rebels).
## Used only for rebellion events where attacker_id is not available.
func _name_to_id(name: String) -> int:
	if _header.is_empty():
		return -1
	for p in _header.get("players", []):
		if p.get("name", "") == name:
			return p.get("id", -1)
	return -1
