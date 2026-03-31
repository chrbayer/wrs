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
	})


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
		_events.append({
			"type": "combat",
			"turn": turn,
			"system": report["system_id"],
			"attacker": report["attacker_id"],
			"defender": report["defender_id"],
			"atk_fighters": report["attacker_fighters"],
			"atk_bombers": report["attacker_bombers"],
			"def_fighters": report["defender_fighters"],
			"def_bombers": report["defender_bombers"],
			"atk_remaining": report["remaining_fighters"] if report["winner_id"] == report["attacker_id"] else 0,
			"def_remaining": report["remaining_fighters"] if report["winner_id"] == report["defender_id"] else 0,
			"captured": report.get("conquest_occurred", false),
		})


## Log a human or AI fleet dispatch.
## subtype: "" = normal send, "patrol" = patrol fleet, "intercept" = intercept fleet
func log_fleet_sent(turn: int, player_id: int, is_ai: bool,
		from_id: int, to_id: int,
		fighters: int, bombers: int,
		target_owner: int, target_fighters: int,
		subtype: String = "") -> void:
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
##        "formed" | "formation_failed" | "terminate_initiated" | "dissolved"
## negotiation_id / alliance_id: include only if relevant (pass "" otherwise).
func log_alliance_event(turn: int, event: String,
		player_a: int, player_b: int,
		negotiation_id: String = "", alliance_id: String = "") -> void:
	if not enabled or log_level < LOG_FULL:
		return
	var ev := {
		"type": "alliance_event",
		"turn": turn,
		"event": event,
		"player_a": player_a,
		"player_b": player_b,
	}
	if negotiation_id != "":
		ev["negotiation_id"] = negotiation_id
	if alliance_id != "":
		ev["alliance_id"] = alliance_id
	_events.append(ev)


# ── Finalisation ─────────────────────────────────────────────────────────────

## Assemble the complete game dictionary.  Call from _show_game_over.
## game: the main.gd Node (used to collect final state).
func finish_game(winner_id: int, turns: int, game: Node) -> Dictionary:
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
func finish_and_write(winner_id: int, turns: int, game: Node, path: String) -> Dictionary:
	var d := finish_game(winner_id, turns, game)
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
