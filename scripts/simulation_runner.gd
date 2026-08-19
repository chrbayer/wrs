extends Node

## FUT-32 — Headless AI-vs-AI simulation runner.
##
## Usage (from the project root):
##   godot --headless --path . -- --sim \
##     --players=4 --tactics=RUSH,FORTRESS,BALANCED,ECONOMY \
##     --games=100 --map=medium --seed=42 --out=/tmp/results \
##     --victory=dom60 --log-level=full
##
## LLM players (FUT-37): use tactic "LLM" or "LLM:<persona>" per slot; needs a reasoning-free llama-server
## on LlmConfig.ENDPOINT (see FUT-37 §15). LLM turns are async, so games run one at a time and slowly.
##   godot --headless --path . -- --sim --players=4 \
##     --tactics=LLM:warlord,LLM:merchant,LLM:warden,LLM:opportunist \
##     --games=1 --map=small --seed=42 --max-turns=80 --out=/tmp/llm_sim
##
## CLI arguments:
##   --players=N          Number of AI slots (default: 4)
##   --tactics=T1,T2,...  Tactic per slot, cycled if fewer than players
##                        Values: RUSH, FORTRESS, BALANCED, ECONOMY, BOMBER, RANDOM, LLM[:persona]
##   --games=N            Number of games to run (default: 100)
##   --max-turns=N        Turn cap per game (default: 500; lower for quick LLM smoke tests)
##   --map=SIZE           Map size: small, medium, large (default: medium)
##   --seed=N             Base RNG seed; game i uses seed+i (default: 0)
##   --out=DIR            Output directory (default: user://sim_results)
##   --victory=COND       Victory condition (default: dom60):
##                          dom60    — player controlling ≥60% of total production wins
##                          dom75    — player controlling ≥75% of total production wins
##                          conquest — last player standing wins
##   --log-level=LEVEL    off|result|summary|full (simulator treats off as full)
##   --rebels=0|1         Rebellion mechanic on/off (default: 1)
##   --marauders=0|1        Marauder attacks on/off (default: 1)
##   --contested=0|1      Contested Systems mechanic on/off (default: 0)
##   --allied-victory=0|1 Allied (shared) victory on/off (default: 0) — FUT-44
##   --heuristic-diplomacy=0|1  Apply the heuristic AI's alliance actions (default: 0) — ToDo #143.
##                        OFF by default so existing heuristic baselines stay comparable.
##   --blocs=0|1          Alliances may grow past two (default: 1). 0 = strictly pairwise — ToDo #126
##
## Output:
##   <out>/games.jsonl   — one JSONL line per completed game
##   <out>/summary.json  — aggregated win rates, avg turns, etc.

const MAX_TURNS := 500  # Safety cap against FORTRESS infinite games

# Parsed CLI configuration
var _cfg: Dictionary = {}

# Accumulated game results
var _results: Array = []


func _ready() -> void:
	if not _parse_args():
		get_tree().quit(1)
		return

	# Cap the headless main-loop FPS. LLM turns await HTTP responses; without a cap the SceneTree spins
	# frames at max speed while a coroutine is suspended → a full CPU core burned just waiting. 30 FPS
	# detects the response within ~33 ms (negligible vs seconds-long LLM calls). The synchronous heuristic
	# game loop never yields to frames, so its throughput is unaffected.
	Engine.max_fps = 30

	var tactic_names: Array = []
	var _hdr_personas: Array = _cfg.get("personas", [])
	for i in range(_cfg["tactics"].size()):
		var t = _cfg["tactics"][i]
		var nm: String = Player.TACTIC_NAMES.get(t, "?")
		if t == Player.AiTactic.LLM and i < _hdr_personas.size() and str(_hdr_personas[i]) != "":
			nm += ":" + str(_hdr_personas[i])
		tactic_names.append(nm)
	print("Simulator: %d games, %d players [%s], map=%s, victory=%s, seed=%d, log-level=%s" % [
		_cfg["games"], _cfg["tactics"].size(),
		" | ".join(tactic_names),
		_cfg["map"], _cfg["victory"], _cfg["base_seed"], _cfg["log_level_name"]
	])

	var out_dir: String = _cfg["out"]
	DirAccess.make_dir_recursive_absolute(out_dir)
	var games_path := out_dir.path_join("games.jsonl")
	# Truncate/create output file at start
	var f := FileAccess.open(games_path, FileAccess.WRITE)
	if f:
		f.close()

	var total_games: int = _cfg["games"]
	var idx_width: int = str(total_games).length()
	var rng_seed: int = _cfg["base_seed"]
	for game_idx in range(total_games):
		var game_seed: int = rng_seed + game_idx
		# Header line: [  1/100] RUSH | FORTRESS | ...  seed=42
		var _idx_str := str(game_idx + 1).lpad(idx_width)
		print("[%s/%d] %s  seed=%d" % [
			_idx_str, total_games,
			" | ".join(tactic_names), game_seed
		])
		var result: Dictionary = await _run_one_game(game_seed, games_path)
		_results.append(result)

	_write_summary(out_dir)
	print("Simulator: done. Results in %s" % out_dir)
	# ⚠ Ein fehlgeschlagener Replay MUSS den Exit-Code tragen. Hier stand `quit(0)` unbedingt — ein
	# Abnahmeschritt, der immer 0 zurueckgibt, besteht auch dann, wenn er nichts geprueft hat.
	for _r in _results:
		if (_r as Dictionary).get("replay", false) and not (_r as Dictionary).get("ok", true):
			get_tree().quit(1)
			return
	get_tree().quit(0)


# ── Single game ───────────────────────────────────────────────────────────────

func _run_one_game(game_seed: int, games_path: String) -> Dictionary:
	# Instantiate main.tscn headlessly
	var scene := load("res://scenes/main.tscn")
	var game: Node = scene.instantiate()

	var tactics: Array = _cfg["tactics"]
	var n: int = tactics.size()
	game.player_count = n

	var _sz_bases := {"small": 8, "medium": 15, "large": 22}
	var _sz_per   := {"small": 3, "medium": 5,  "large": 7}
	var map: String = _cfg["map"]
	game.system_count = _sz_bases.get(map, 15) + n * _sz_per.get(map, 5)
	game.game_galaxy_size = map
	game.game_rebels_enabled           = _cfg.get("rebels", true)
	game.game_marauders_enabled          = _cfg.get("marauders", true)
	game.game_contested_enabled = _cfg.get("contested", false)
	game.game_allied_victory = _cfg.get("allied_victory", false)  # FUT-44
	# ToDo #126 — the bloc module. Set on the RULESET, which is what AllianceRules reads; the legacy
	# game_*_enabled bools have no counterpart here. normalize() then enforces the dependency.
	game.game_ruleset.blocs = bool(_cfg.get("blocs", true))
	game.game_ruleset.normalize()
	# ⚠ ToDo #114 — this line was MISSING, and the game object kept main.gd's default "conquest" while
	# the harness evaluated whatever --victory said. So in every LLM simulation ever run, the model was
	# told "win by CONQUEST — be the last empire standing" and the engine ended the game on a production
	# share. The two halves of the same run disagreed about what winning means.
	# Third time the simulation runner lacks wiring that MP and hotseat have (see #104, #105).
	game.game_victory_condition = str(_cfg.get("victory", "dom60"))
	game.server_mode = true
	add_child(game)

	# Build player configs (all AI)
	var personas: Array = _cfg.get("personas", [])
	var player_configs: Array = []
	for i in range(n):
		player_configs.append({"is_ai": true, "tactic": tactics[i], "name": ""})

	# Capture seed and start
	seed(game_seed)
	game._game_seed = game_seed
	game._start_game(player_configs)

	# ToDo #182 — SCHNAPPSCHUSS-WIEDERGABE: den gespeicherten Zustand ueber die frisch gestartete Partie
	# legen, dann genau EINE Runde spielen und die Wirkung melden.
	#
	# ⚠ Warum hier und nicht in einem eigenen Werkzeug: der Aufbau einer headless spielbaren Partie ist
	# nicht trivial — `_start_game` haengt an `game_galaxy_size`, `system_count` und der Szenenstruktur,
	# und ein nachgebauter Aufbau lieferte mir vier Spieler mit NULL Sternen. Der Simulator kann es
	# nachweislich; ihn zu benutzen ist billiger und sicherer, als den Aufbau ein fuenftes Mal
	# abzuschreiben. Dieselbe Ueberlegung wie bei `resolve_one_turn`.
	if not str(_cfg.get("replay_snapshot", "")).is_empty():
		return await _replay_snapshot(game, str(_cfg["replay_snapshot"]), n)

	# FUT-45 P2/P6: ruleset module overrides (e.g. --diplomacy=0 --stations=0). _start_game already built
	# game_ruleset from the engine toggles; these override individual modules not yet exposed as toggles so
	# reduced rulesets can be simulated. Applied post-start, then normalised for the dependency graph.
	var _ov: Dictionary = _cfg.get("ruleset_overrides", {})
	if not _ov.is_empty():
		for _k in _ov:
			game.game_ruleset.set(_k, _ov[_k])
		game.game_ruleset.normalize()

	# FUT-37: assign each LLM slot its persona (start-position-stable, since seed fixes the map), then
	# refresh its persona display name so the logs match the explicit persona (init named it from the
	# round-robin persona before this override).
	for i in range(n):
		if tactics[i] == Player.AiTactic.LLM and i < personas.size():
			game.players[i].llm_persona = personas[i]
			game.players[i].apply_persona_name()

	# Set up logger (always on for simulator)
	game._game_logger.enabled = true
	game._game_logger.log_level = _cfg["log_level"]
	var player_infos: Array = []
	for p in game.players:
		player_infos.append({
			"id": p.id, "name": p.player_name, "is_ai": true,
			"tactic": Player.TACTIC_NAMES.get(p.ai_tactic, ""),
		})
	game._game_logger.start_game(game_seed, "sim", player_infos, map, game.system_count)

	# Synchronous turn loop
	var winner_id := -1
	var ally_id := -1           # FUT-44: shared-victory partner (or -1)
	var all_allies: Array = []  # FUT-49 V-07: every co-winner, since a bloc of three can share a win
	var allied_victory: bool = _cfg.get("allied_victory", false)
	var timed_out := false
	printraw("          ")  # indent for dot progress line
	while game.current_turn <= _cfg["max_turns"]:
		# ToDo #182 — Schnappschuss GANZ am Rundenanfang: vor den Dauerauftraegen und vor PHASE 1.
		#
		# ⚠ Diese Zeile stand einmal weiter unten, direkt vor `resolve_one_turn` — dem Kommentar nach
		# "vor der Aufloesung", und das stimmte auch. Nur waren die Zuege dieser Runde da laengst
		# erteilt UND angewandt: der Replay fragte die KI nach einer Runde, die sie schon entschieden
		# hatte, die Garnison war verplant, die Flotten unterwegs — und er bekam bei allen vier
		# Spielern null Flottenbefehle zurueck. Das sah nach einem KI-Fehler aus und war der Zeitpunkt.
		# Der Schnappschuss muss den Zustand tragen, aus dem die Entscheidungen HERVORGEHEN.
		if not _cfg["snapshot_dir"].is_empty() \
				and str(game.current_turn) in _cfg["snapshot_turns"]:
			# ⚠ Der SEED benennt den Schnappschuss, nicht ein Laufindex: derselbe Seed erzeugt dieselbe
			# Partie, also ist der Name reproduzierbar und ueber Laeufe hinweg vergleichbar.
			var _sp: String = "%s/snap_s%d_t%d.json" % [_cfg["snapshot_dir"], game_seed,
				game.current_turn]
			if game.write_save_envelope(_sp, "snap_s%d_t%d" % [game_seed, game.current_turn]):
				printraw("S")

		# Standing orders first (mirrors _resolve_turn in GameSession)
		for pid in range(n):
			if not game._is_player_eliminated(pid):
				game._execute_standing_orders(pid)

		# FUT-46 S2: SIMULTANEOUS resolution — PHASE 1 gather every player's decisions against the
		# start-of-round state (nothing applied yet, so no player sees another's this-turn orders), PHASE 2
		# apply them all. Replaces the old reactive "compute+apply per player" loop.
		var gathered: Dictionary = {}  # pid -> decisions
		for pid in range(n):
			if game._is_player_eliminated(pid):
				continue
			var tactic_int: int = game.players[pid].ai_tactic
			if tactic_int == Player.AiTactic.LLM:
				# FUT-37: async local-model turn. update_system_memory reflects the start-of-round state.
				var llm = game._get_llm_controller(pid, game.players[pid].llm_persona)
				game.update_system_memory_for_player(pid)
				gathered[pid] = await llm.execute_turn_async(
					pid, tactic_int, game.systems, game.fleets_in_transit, game.system_memory,
					game.shield_lines, game.shield_activations, game.stations,
					game.players[pid].ai_state, game.pending_combat_reports.get(pid, []),
					game.current_turn, game.alliances, game.alliance_negotiations, game.players,
					game._contested_system_ids, game._next_contested_rotation_turn, game._chat_messages,
					game._relations_to_array())  # FUT-47
			else:
				# ⚠ ToDo #155 — `game.alliance_negotiations` was MISSING here, and the parameter had a
				# default of []. So in the simulation — and only there — the heuristic saw no open
				# negotiations at all: Phase B never ran, it never approved and never rejected an
				# incoming offer. That is why 83 % of negotiations expired unanswered and why bloc
				# admissions completed 0 of 117 times. Pacts formed only when both sides happened to
				# propose to each other independently.
				gathered[pid] = GameSession.compute_ai_decisions(
					game, pid, tactic_int, game.players[pid].ai_state,
					game.pending_combat_reports.get(pid, []), game.current_turn,
					game.alliance_negotiations)
		# PHASE 2 — apply every gathered decision (order is mechanically neutral: fleets launch this turn
		# regardless, combat/movement happen in _process_turn_end).
		for pid in range(n):
			if not gathered.has(pid):
				continue
			var decisions: Dictionary = gathered[pid]
			game.players[pid].ai_state = GameSession.apply_decisions(
				game, pid, decisions, game.current_turn).get("new_ai_state", {})
			# ToDo #143 — heuristic diplomacy is applied only when asked for.
			#
			# ⚠ The default stays OFF, and deliberately: every heuristic balance baseline in this project
			# was measured without it (the shield tests, the tactic win rates, FUT-46's 640 games). Turning
			# it on by default would silently invalidate all of them. The flag makes the effect MEASURABLE
			# without moving the ground under the existing numbers — and until #137/#141/#142 the branch
			# had nothing worth measuring anyway: it decided from "do I know an enemy", which is always
			# true, and every persona decided identically.
			var _is_llm: bool = game.players[pid].ai_tactic == Player.AiTactic.LLM
			if _is_llm or _cfg.get("heuristic_diplomacy", false):
				# FUT-37 Phase 1: apply_decisions returns the diplomacy actions but does not apply them.
				game._apply_diplomacy_actions(pid, decisions.get("diplomacy_actions", []))
				# FUT-37 Phase 2: post the LLM's chat message (LLMs read each other's in-sim). Heuristic
				# players have nothing to say, so this stays on the LLM branch.
				var _cm: Dictionary = decisions.get("chat_message", {}) if _is_llm else {}
				if not _cm.is_empty():
					game._post_llm_chat(pid, str(_cm.get("text", "")), int(_cm.get("recipient_id", -1)))

		# FUT-32: snapshot active players before resolution
		var active_before: Array[int] = []
		for pid in range(n):
			if not game._is_player_eliminated(pid):
				active_before.append(pid)

		# ToDo #182 — eine Aufloesung, zwei Nutzer. `active_before` bleibt hier, der Callback schliesst
		# darueber; es wird VOR der Aufloesung gebildet und gehoert dem Aufrufer.
		var _vr: Dictionary = resolve_one_turn(game, _cfg.get("victory", "dom60"), allied_victory, n,
			func():

			# Log newly eliminated players; emit progress char immediately
			var _any_elim := false
			for pid in active_before:
				if game._is_player_eliminated(pid):
					game._game_logger.log_eliminated(game.current_turn, pid, -1)
					_any_elim = true
			printraw("*" if _any_elim else ".")

			# Per-turn snapshot
			game._game_logger.end_turn(game.current_turn, game)

		)
		if int(_vr["winner"]) >= 0:
			winner_id = int(_vr["winner"])
			var _va: Array = _vr["allies"]
			ally_id = int(_va[0]) if not _va.is_empty() else -1
			all_allies = _va.duplicate()
			break

		var still_alive := 0
		for pid in range(n):
			if not game._is_player_eliminated(pid):
				still_alive += 1
		if still_alive == 0:
			break

	if game.current_turn > _cfg["max_turns"]:
		timed_out = true

	# Collect result
	var result: Dictionary = game._game_logger.finish_game(winner_id, game.current_turn - 1, game, ally_id)
	result["timed_out"] = timed_out
	# ⚠ `co_winner` holds ONE id, which was enough while only pairs could share a win. Since V-07 a bloc
	# of three can win together, and the first such win was recorded as a two-way one. The full list is
	# kept beside it rather than changing the old field, so existing analyses keep reading.
	result["co_winners"] = all_allies
	GameLogger.write_game(games_path, result)

	# Build sorted elimination suffix shared by all outcome lines
	var elim_parts: Array = []
	var elim_list: Array = []
	for pid in range(result.get("elimination_turns", []).size()):
		var et: int = result["elimination_turns"][pid]
		if et >= 0:
			elim_list.append({"turn": et, "pid": pid})
	elim_list.sort_custom(func(a, b): return a["turn"] < b["turn"])
	for entry in elim_list:
		elim_parts.append(_slot_label(game, entry["pid"]))
	var elim_suffix: String = " (elim: %s)" % ", ".join(elim_parts) if not elim_parts.is_empty() else ""

	# Result line: dots  T=73  RUSH wins  (or "timeout")
	var winner_label: String
	if timed_out:
		winner_label = "TIMEOUT" + elim_suffix
	elif winner_id >= 0 and winner_id < game.players.size():
		if ally_id >= 0 and ally_id < game.players.size():
			# FUT-44: shared (allied) victory — name both partners.
			winner_label = "%s + %s win together%s" % [_slot_label(game, winner_id), _slot_label(game, ally_id), elim_suffix]
		else:
			winner_label = "%s wins%s" % [_slot_label(game, winner_id), elim_suffix]
	else:
		winner_label = "draw" + elim_suffix
	print("  T=%d  %s" % [game.current_turn - 1, winner_label])

	# Immediate cleanup: queue_free() is deferred and never executes in the
	# synchronous headless loop, causing "ObjectDB instances leaked" at exit.
	# FUT-37: LLM controllers own use_threads HTTPRequest nodes. Freeing one synchronously makes its
	# destructor emit request_completed on the half-freed node (Godot warns + can crash). Cancel, then
	# queue_free the controllers and let one frame process so Godot tears them down cleanly — before the
	# synchronous game.free() below, which the heuristic path relies on staying leak-free.
	if not game._llm_controllers.is_empty():
		game._cancel_all_llm_inference()
		for _pid in game._llm_controllers.keys():
			var _c = game._llm_controllers[_pid]
			if is_instance_valid(_c):
				_c.queue_free()
		game._llm_controllers.clear()
		await get_tree().process_frame
	remove_child(game)
	game.free()
	return result


## FUT-37: slot label for result lines — tactic name, plus the persona for LLM slots ("LLM:warlord").
func _slot_label(game: Node, pid: int) -> String:
	var label: String = Player.TACTIC_NAMES.get(game.players[pid].ai_tactic, "?")
	if game.players[pid].ai_tactic == Player.AiTactic.LLM:
		var persona: String = str(game.players[pid].llm_persona)
		if not persona.is_empty():
			label += ":" + persona
	return label


# ── Summary ───────────────────────────────────────────────────────────────────

func _write_summary(out_dir: String) -> void:
	var total: int = _results.size()
	if total == 0:
		return

	var tactics: Array = _cfg["tactics"]
	var tactic_names: Array = []
	for t in tactics:
		tactic_names.append(Player.TACTIC_NAMES.get(t, "?"))

	var wins_by_tactic: Dictionary = {}
	var wins_by_slot: Dictionary = {}
	var total_turns: float = 0.0
	var timed_out_count: int = 0
	var elim_turns_sum: Dictionary = {}  # tactic_name -> sum
	var elim_turns_count: Dictionary = {}  # tactic_name -> count

	for tn in tactic_names:
		wins_by_tactic[tn] = 0
		wins_by_slot[tn] = 0
		elim_turns_sum[tn] = 0
		elim_turns_count[tn] = 0

	for r in _results:
		total_turns += r.get("turns", 0)
		if r.get("timed_out", false):
			timed_out_count += 1
		var w: int = r.get("winner", -1)
		if w >= 0 and w < tactic_names.size():
			var wt: String = tactic_names[w]
			wins_by_tactic[wt] = wins_by_tactic.get(wt, 0) + 1
			wins_by_slot[wt] = wins_by_slot.get(wt, 0) + 1  # slot == tactic here
		# Elimination turns per tactic
		var elim: Array = r.get("elimination_turns", [])
		for pid in range(elim.size()):
			var et: int = elim[pid]
			if et >= 0 and pid < tactic_names.size():
				var tn2: String = tactic_names[pid]
				elim_turns_sum[tn2] = elim_turns_sum.get(tn2, 0) + et
				elim_turns_count[tn2] = elim_turns_count.get(tn2, 0) + 1

	var win_rates: Dictionary = {}
	for tn in wins_by_tactic:
		win_rates[tn] = float(wins_by_tactic[tn]) / float(total)

	var avg_elim_turns: Dictionary = {}
	for tn in elim_turns_count:
		var cnt: int = elim_turns_count[tn]
		avg_elim_turns[tn] = float(elim_turns_sum[tn]) / float(cnt) if cnt > 0 else -1.0

	var summary := {
		"config": {
			"tactics": tactic_names,
			"games": total,
			"map": _cfg["map"],
			"base_seed": _cfg["base_seed"],
			"log_level": _cfg["log_level_name"],
			"rebels": _cfg["rebels"],
			"marauders": _cfg["marauders"],
			"contested": _cfg["contested"],
			"allied_victory": _cfg["allied_victory"],
			"blocs": _cfg["blocs"],
			"heuristic_diplomacy": _cfg["heuristic_diplomacy"],
		},
		"total_games": total,
		"games_timed_out": timed_out_count,
		"avg_turns": total_turns / float(total),
		"win_rates": win_rates,
		"avg_elimination_turn_by_tactic": avg_elim_turns,
	}

	var path := out_dir.path_join("summary.json")
	var sf := FileAccess.open(path, FileAccess.WRITE)
	if sf:
		sf.store_string(JSON.stringify(summary, "\t"))
		sf.close()
		print("Simulator: summary written to %s" % path)


# ── CLI parsing ───────────────────────────────────────────────────────────────

func _parse_args() -> bool:
	var raw := OS.get_cmdline_user_args()
	if not "--sim" in raw:
		return false  # Not invoked as simulator
	# FUT-37: LLM endpoints via the SAME flags SP/MP use (CLI > env > default), so a sim can point at a
	# remote server or enable the llama chat author without env vars: --llm-endpoint / --llm-chat-endpoint.
	LlmConfig.apply_cli_overrides(raw)

	var args: Dictionary = {}
	for arg in raw:
		if "=" in arg:
			var parts := arg.split("=", true, 1)
			args[parts[0].lstrip("-")] = parts[1]
		else:
			args[arg.lstrip("-")] = true

	var players_n: int = int(args.get("players", 4))
	var tactics_raw: String = args.get("tactics", "RUSH,FORTRESS,BALANCED,ECONOMY")
	var tactic_list: Array = []
	var persona_list: Array = []  # FUT-37: per-slot LLM persona from "LLM:persona" tokens ("" = LlmConfig default)
	var name_to_tactic: Dictionary = {}
	for k in Player.TACTIC_NAMES:
		name_to_tactic[Player.TACTIC_NAMES[k].to_upper()] = k
	for tn in tactics_raw.split(","):
		var tok := tn.strip_edges()
		var persona := ""
		var colon := tok.find(":")
		if colon != -1:  # e.g. "LLM:warlord" → tactic LLM, persona "warlord"
			persona = tok.substr(colon + 1).strip_edges()
			tok = tok.substr(0, colon)
		var t = name_to_tactic.get(tok.to_upper(), Player.AiTactic.BALANCED)
		tactic_list.append(t)
		persona_list.append(persona)
	# Pad or trim to players_n
	while tactic_list.size() < players_n:
		tactic_list.append(Player.AiTactic.BALANCED)
		persona_list.append("")
	if tactic_list.size() > players_n:
		tactic_list = tactic_list.slice(0, players_n)
		persona_list = persona_list.slice(0, players_n)

	# Simulator default is full; "off" is mapped to full as well (simulator always logs)
	var log_level: int = GameLogger.parse_cli_log_level(GameLogger.LOG_FULL)
	if log_level < 0:
		log_level = GameLogger.LOG_FULL
	var log_level_name: String = args.get("log-level", "full").to_lower()

	var victory_raw: String = args.get("victory", "dom60").to_lower()
	if not victory_raw in ["conquest", "dom75", "dom60"]:
		victory_raw = "dom60"

	_cfg = {
		"games": int(args.get("games", 100)),
		"tactics": tactic_list,
		"personas": persona_list,
		"map": args.get("map", "medium"),
		"base_seed": int(args.get("seed", 0)),
		"out": args.get("out", "user://sim_results"),
		# ToDo #182 — Zustandsschnappschuesse: `--snapshot-turns=10,25,40 --snapshot-dir=/pfad`.
		# Geschrieben wird VOR der Auflösung der genannten Runde, also genau der Zustand, auf dem die
		# Zuege dieser Runde entschieden wurden — sonst bewertete man Zuege gegen ein Brett, das es zum
		# Entscheidungszeitpunkt nicht gab.
		"snapshot_turns": (args.get("snapshot-turns", "").split(",", false)
			if args.get("snapshot-turns", "") != "" else []),
		"snapshot_dir": args.get("snapshot-dir", ""),
		"replay_snapshot": args.get("replay-snapshot", ""),
		"replay_orders": args.get("replay-orders", ""),
		"dump_orders": args.get("dump-orders", ""),
		"expect": args.get("expect", ""),
		"log_level": log_level,
		"log_level_name": log_level_name,
		"victory": victory_raw,
		"rebels": args.get("rebels", "1") != "0",
		"marauders": args.get("marauders", args.get("raiders", "1")) != "0",
		"contested": args.get("contested", "0") != "0",
		"allied_victory": args.get("allied-victory", "0") != "0",
		"blocs": args.get("blocs", "1") != "0",
		"heuristic_diplomacy": args.get("heuristic-diplomacy", "0") != "0",
		"max_turns": int(args.get("max-turns", MAX_TURNS)),
	}
	# FUT-45 P2/P6: per-module ruleset overrides via flags named exactly like the Ruleset fields
	# (e.g. --diplomacy=0 --stations=0 --shields=0 --raid_mode=0). Applied after _start_game in _run_one_game.
	var ov := {}
	for k in Ruleset.KEYS:
		if args.has(k):
			ov[k] = str(args[k]) != "0"
	_cfg["ruleset_overrides"] = ov
	return true


## ToDo #182 — DIE RUNDENAUFLOESUNG DES SIMULATORS, an EINER Stelle.
##
## Sie stand inline in der Spielschleife und wird ein zweites Mal gebraucht: das Snapshot-Werkzeug laedt
## einen gespeicherten Zustand, wendet gegebene Zuege an und loest GENAU EINE Runde auf. Sie dort
## abzuschreiben waere die vierte Kopie einer Sequenz gewesen, die es dreimal gibt — und der Kommentar
## im Rumpf haelt fest, was die dritte gekostet hat: 49 Kuendigungen ohne eine einzige Aufloesung ueber
## sieben archivierte Laeufe, weil dem Simulator zwei Zeilen fehlten.
##
## ⚠ Bewusst NICHT ueber die drei Engines vereinheitlicht. SP und MP gehen beide durch `_check_victory()`,
## das `_update_total_bloc_state`/`_dissolve_total_bloc` enthaelt; der Simulator rollt sie aus, weil er
## den Sieger als WERT braucht statt als Bildschirm. Begruendeter Unterschied, keine Drift — nachgeprueft,
## bevor hier etwas angefasst wurde.
##
## ⚠ `after_combat` haelt die HARNESS-Anteile draussen (Fortschrittspunkt, Eliminations-Log,
## Rundenschnappschuss). Die sitzen MITTEN in der Sequenz — zwischen Kampfaufloesung und
## Rundenzaehler —, lassen sich also nicht ans Ende schieben, ohne genau die Reihenfolge zu aendern, die
## hier bewahrt werden soll. Das Snapshot-Werkzeug uebergibt nichts und bekommt die reine Aufloesung.
##
## Rueckgabe: {"winner": int, "allies": Array}; winner < 0 heisst "kein Sieger, weiterspielen".
static func resolve_one_turn(game, victory: String, allied_victory: bool, n: int,
		after_combat: Callable = Callable()) -> Dictionary:
	game._process_turn_end()
	if after_combat.is_valid():
		after_combat.call()
	game.current_turn += 1
	game._purge_blip_memory()

	# ⚠ Alliance expirations and terminations — the simulation did NOT do this, and it silently
	# distorted every archived run: 49 `terminate_initiated` events across 7 runs, ZERO dissolutions.
	# A pact stays "terminating" for ever, and AL-23a says a terminating pact still BINDS, so two
	# players who broke their alliance could never fight again. That is very probably where the
	# stalemates in those runs came from — an artefact of the harness, not a property of the balance.
	# MP does this in _resolve_turn (AL-32), hotseat in _advance_to_next_player (AL-35); the sim is
	# the third caller and simply never had it.
	game._hotseat_process_alliance_expirations()
	game._hotseat_process_alliance_terminations()

	# Update is_eliminated flag (mirrors GameSession._resolve_turn)
	for pid in range(n):
		if not game.players[pid].is_eliminated and game._is_player_eliminated(pid):
			game.players[pid].is_eliminated = true

	# Victory — through main.gd's OWN decision, not a copy of it. This block used to mirror
	# _check_victory by hand, which meant every balance measurement ran a second, silently diverging
	# rule: when the bloc victory (V-07) landed in main.gd, this copy still summed exactly two
	# players, so a measurement of the bloc rules would have reported on a check that could not see
	# a bloc. _victory_result() is UI-free precisely so this caller can use it.
	var vres: Dictionary = game._victory_result(victory, allied_victory)
	if int(vres["winner"]) >= 0:
		return {"winner": int(vres["winner"]), "allies": (vres["allies"] as Array).duplicate()}
	# ToDo #132: the cap is gone; what main.gd now does after a turn without a winner is maintain the
	# "bloc holds everyone" marker, because the confirmation round counts from that turn. Mirroring the
	# ENGINE call rather than a copy of its logic — V-07a was exactly this omission.
	game._update_total_bloc_state()
	game._dissolve_total_bloc()   # ToDo #135: no-op with shared victory on
	return {"winner": -1, "allies": []}


## ToDo #182 — einen Schnappschuss laden, EINE Runde aufloesen, die Wirkung je Spieler melden.
##
## Zwei Verwendungen aus einem Mechanismus:
##   Release-Absicherung — Heuristik-Zuege auf festen Schnappschuessen sind deterministisch, jede
##     Aenderung an Kampf, Produktion, Rebellion oder Buendnisaufloesung faellt sofort auf.
##   Zugbewertung — misst die tatsaechliche WIRKUNG statt der Uebereinstimmung mit einer Vorberechnung.
##
## ⚠ Gemessen wird EINE Runde. Ein Zug, der kurzfristig verliert, kann langfristig richtig sein; das
## entscheidet dieses Werkzeug nicht.
func _replay_snapshot(game, path: String, n: int) -> Dictionary:
	if not game.load_game_from(path):
		printerr("[replay] Schnappschuss nicht ladbar: %s" % path)
		return {"replay": true, "ok": false, "reason": "unreadable"}
	# ⚠ Vakuum-Riegel: ein Werkzeug, dessen Erfolgsmeldung auch bei leerem Zustand kommt, prueft nichts.
	if game.systems.is_empty() or game.players.is_empty():
		printerr("[replay] leerer Zustand: %d Sterne, %d Spieler" % [game.systems.size(),
			game.players.size()])
		return {"replay": true, "ok": false, "reason": "empty"}
	var pn: int = game.players.size()

	# ⚠ SV-25 — TYPtest auf dem geladenen Gedaechtnis, kein Werttest. JSON macht aus 26 eine 26.0:
	# numerisch gleich, aber die KI fragt an sieben Stellen `x is int`, um Gewusstes von `"?"` zu
	# unterscheiden. Kam eine Zahl als Float zurueck, galt die ganze erinnerte Lage als unbekannt und
	# die KI rechnete mit ihren Ersatzwerten — still, in JEDEM geladenen Spielstand. Der Riegel steht
	# hier und nicht im save/load-Test, weil dessen headless-Ladepfad an fehlenden UI-Knoten abbricht,
	# BEVOR das Gedaechtnis gesetzt wird: dort waere er gruen, ohne je eine Zahl gesehen zu haben.
	var mem_int := 0
	var mem_float := 0
	for _pid in game.system_memory:
		for _sid in game.system_memory[_pid]:
			var _e: Dictionary = game.system_memory[_pid][_sid]
			for _f in ["owner_id", "fighter_count", "bomber_count", "battery_count", "seen_turn"]:
				var _v = _e.get(_f, "?")
				if _v is int:
					mem_int += 1
				elif typeof(_v) == TYPE_FLOAT:
					mem_float += 1
	# Ein Zaehler deckt beides ab: die Regression (Floats > 0) UND den Leerlauf (int == 0).
	if mem_float > 0 or mem_int == 0:
		printerr("[replay] GEDAECHTNIS-TYPEN falsch: %d int, %d FLOAT (SV-25)" % [mem_int, mem_float])
		return {"replay": true, "ok": false, "reason": "memory_types",
			"mem_int": mem_int, "mem_float": mem_float}
	print("[replay] Gedaechtnis: %d gemerkte Zahlen, alle int (SV-25)" % mem_int)

	# ⚠ Zufallsstrom NACH dem Laden neu setzen. Der Aufbau vor dem Laden verbraucht Zufall, und wie
	# viel haengt an `--map` und `--tactics` — derselbe Schnappschuss lieferte mit `--map=small` 180
	# und ohne 186 Jaeger. Ein Goldwert darf nicht an Argumenten haengen, die das Brett gar nicht mehr
	# bestimmen: ab hier entscheidet nur noch Schnappschuss + Seed.
	seed(int(_cfg.get("base_seed", 0)))

	var before: Dictionary = _measure_state(game, pn)

	# Der Rundenanfang muss dem normalen Lauf gleichen: dort laufen die Dauerauftraege VOR PHASE 1,
	# und ihre Flotten stehen der KI in derselben Runde nicht mehr als Garnison zur Verfuegung.
	for _pid in range(pn):
		if not game._is_player_eliminated(_pid):
			game._execute_standing_orders(_pid)

	# ⚠ ZWEI SCHICHTEN, und die Trennung ist der ganze Punkt.
	#
	#   `--replay-orders=<datei>`  Zuege kommen als DATEN aus der Fixture. Persona-frei und vollstaendig
	#     deterministisch: geprueft wird ausschliesslich die ENGINE — Kampf, Produktion, Rebellion,
	#     Buendnisaufloesung, Sieg. Eine Aenderung an der KI bewegt die Erwartung NICHT.
	#   ohne die Option         Zuege kommen von der KI (Heuristik oder LLM). Das ist eine MESSUNG, kein
	#     Goldwert — beim LLM waere einer ohnehin unmoeglich (Reproduktion 0 von 10 auf echten Brettern).
	#
	# Ohne die Trennung wuerde ein Release-Test KI- und Engine-Aenderungen vermischen: er schlaege an,
	# wenn sich eine Persona aendert, und eine echte Engine-Aenderung koennte von einer KI-Aenderung in
	# Gegenrichtung VERDECKT werden.
	var frozen: Dictionary = {}
	var orders_path: String = str(_cfg.get("replay_orders", ""))
	if not orders_path.is_empty():
		var fh := FileAccess.open(orders_path, FileAccess.READ)
		if fh == null:
			printerr("[replay] Zugsatz nicht lesbar: %s" % orders_path)
			return {"replay": true, "ok": false, "reason": "orders_unreadable"}
		var parsed = JSON.parse_string(fh.get_as_text())
		fh.close()
		if typeof(parsed) != TYPE_DICTIONARY:
			printerr("[replay] Zugsatz unbrauchbar: %s" % orders_path)
			return {"replay": true, "ok": false, "reason": "orders_malformed"}
		frozen = _orders_from_json(parsed)

	var used: Dictionary = {}
	var pending: Dictionary = {}  # pid -> decisions (PHASE 1 sammelt, PHASE 2 wendet an)
	for pid in range(pn):
		if game.players[pid].is_eliminated:
			continue
		var dec: Dictionary
		if frozen.is_empty():
			# SCHICHT B — die Zuege kommen von der KI. Und der LLM-Zweig gehoert ausdruecklich dazu:
			# ein Schnappschuss, den nur die Heuristik befahren kann, misst die Zugqualitaet des
			# Modells nicht, um die es geht. Hier steht dieselbe Verzweigung wie im normalen Lauf.
			if int(game.players[pid].ai_tactic) == int(Player.AiTactic.LLM):
				var llm = game._get_llm_controller(pid, game.players[pid].llm_persona)
				game.update_system_memory_for_player(pid)
				dec = await llm.execute_turn_async(
					pid, game.players[pid].ai_tactic, game.systems, game.fleets_in_transit,
					game.system_memory, game.shield_lines, game.shield_activations, game.stations,
					game.players[pid].ai_state, game.pending_combat_reports.get(pid, []),
					game.current_turn, game.alliances, game.alliance_negotiations, game.players,
					game._contested_system_ids, game._next_contested_rotation_turn,
					game._chat_messages, game._relations_to_array())
			else:
				# ⚠ Die Kampfmeldungen der Vorrunde MUESSEN mit: die KI entscheidet aus ihnen
				# (Gegenangriff, Verteidigungsmodus). Hier stand einmal `[]`, und der Replay erzeugte
				# nach einer Kampfrunde still ANDERE Zuege als die Originalpartie.
				dec = GameSession.compute_ai_decisions(game, pid,
					game.players[pid].ai_tactic, game.players[pid].ai_state,
					game.pending_combat_reports.get(pid, []), game.current_turn,
					game.alliance_negotiations)
		else:
			# ⚠ `production_changes` und `fleet_orders` liest apply_decisions DIREKT, nicht ueber .get() —
			# fehlen sie, stuerzt es ab statt still nichts zu tun. Darum hier auffuellen.
			var raw = frozen.get(str(pid), {})
			dec = {"production_changes": raw.get("production_changes", []),
				"fleet_orders": raw.get("fleet_orders", []),
				"patrol_orders": raw.get("patrol_orders", []),
				"intercept_orders": raw.get("intercept_orders", []),
				"station_actions": raw.get("station_actions", []),
				"diplomacy_actions": raw.get("diplomacy_actions", [])}
		# ⚠ ALLE Schluessel, die `apply_decisions` liest. `patrol_orders` fehlte hier einmal, und eine
		# eingefrorene Fixture haette die Patrouillen still verloren — im Vergleich faellt so etwas
		# nicht auf, weil beide Seiten dieselbe Luecke haetten.
		used[str(pid)] = {"production_changes": dec.get("production_changes", []),
			"fleet_orders": dec.get("fleet_orders", []),
			"patrol_orders": dec.get("patrol_orders", []),
			"intercept_orders": dec.get("intercept_orders", []),
			"station_actions": dec.get("station_actions", []),
			"diplomacy_actions": dec.get("diplomacy_actions", [])}
		pending[pid] = dec

	# ⚠ PHASE 2 getrennt, genau wie im normalen Lauf (FUT-46 S2). Hier stand einmal ein einziger
	# Durchlauf, der je Spieler sofort anwandte — und damit entschied p1 gegen ein Brett, auf dem p0s
	# Flotten schon abgeflogen waren. Der Replay erzeugte dadurch andere Zuege als die Originalpartie.
	for pid in range(pn):
		if not pending.has(pid):
			continue
		var dec2: Dictionary = pending[pid]
		game.players[pid].ai_state = GameSession.apply_decisions(game, pid, dec2,
			game.current_turn).get("new_ai_state", {})
		game._apply_diplomacy_actions(pid, dec2.get("diplomacy_actions", []))

	# ⚠ Den benutzten Zugsatz herausschreiben, damit eine Fixture EINMAL aus einem Lauf entsteht und
	# danach eingefroren ist. `ai_state` bleibt bewusst draussen: das ist KI-Innenleben, kein Zug.
	var dump: String = str(_cfg.get("dump_orders", ""))
	if not dump.is_empty():
		var dh := FileAccess.open(dump, FileAccess.WRITE)
		if dh != null:
			dh.store_string(JSON.stringify(_orders_to_json(used), "\t"))
			dh.close()
			print("[replay] Zugsatz geschrieben: %s" % dump)
	var vr: Dictionary = resolve_one_turn(game, _cfg.get("victory", "dom60"),
		_cfg.get("allied_victory", false), pn)
	var after: Dictionary = _measure_state(game, pn)
	print("[replay] %s  T%d->%d  Systeme %s -> %s | Jaeger %s -> %s" % [path.get_file(),
		before["turn"], after["turn"], str(before["systems"]), str(after["systems"]),
		str(before["fighters"]), str(after["fighters"])])

	# ⚠ Der Goldwert-Vergleich muss sagen, WAS sich geaendert hat, nicht nur DASS etwas anders ist.
	# Ein "differs" zwingt den Naechsten, den Lauf von Hand zu wiederholen; "p1 Jaeger 104 -> 97"
	# zeigt sofort, ob eine Kampf- oder eine Produktionsaenderung dahintersteckt.
	var expect_path: String = str(_cfg.get("expect", ""))
	if expect_path.is_empty():
		return {"replay": true, "ok": true, "snapshot": path.get_file(),
			"before": before, "after": after, "winner": int(vr["winner"])}
	var eh := FileAccess.open(expect_path, FileAccess.READ)
	if eh == null:
		printerr("[replay] Erwartung nicht lesbar: %s" % expect_path)
		return {"replay": true, "ok": false, "reason": "expect_unreadable"}
	var exp = JSON.parse_string(eh.get_as_text())
	eh.close()
	if typeof(exp) != TYPE_DICTIONARY:
		printerr("[replay] Erwartung unbrauchbar: %s" % expect_path)
		return {"replay": true, "ok": false, "reason": "expect_malformed"}
	var diffs: Array = []
	for field in ["systems", "fighters", "bombers"]:
		if not (exp as Dictionary).has(field):
			continue
		var want: Array = (exp as Dictionary)[field]
		var got: Array = after[field]
		for pi in range(mini(want.size(), got.size())):
			if int(want[pi]) != int(got[pi]):
				diffs.append("p%d %s %d -> %d" % [pi, field, int(want[pi]), int(got[pi])])
	if int((exp as Dictionary).get("winner", -1)) != int(vr["winner"]):
		diffs.append("Sieger %d -> %d" % [int((exp as Dictionary).get("winner", -1)),
			int(vr["winner"])])
	if diffs.is_empty():
		print("[replay] ERWARTUNG ERFUELLT (%d Spieler)" % pn)
		return {"replay": true, "ok": true, "snapshot": path.get_file(),
			"before": before, "after": after, "winner": int(vr["winner"])}
	printerr("[replay] ERWARTUNG VERFEHLT: %s" % ", ".join(diffs))
	return {"replay": true, "ok": false, "reason": "expect_mismatch",
		"diffs": diffs, "before": before, "after": after}


## ⚠ JSON kennt keinen Vector2. `JSON.stringify` macht daraus den STRING "(385.9, 488.9)", und beim
## Zurueckladen fliegt `var wp: Vector2 = order["waypoint"]` mit "String an Vector2" auseinander —
## eine eingefrorene Fixture waere also unbrauchbar gewesen, und zwar erst beim Anwenden, nicht beim
## Schreiben. Darum hin und zurueck ueber eine ausdrueckliche Form.
static func _orders_to_json(v):
	if v is Vector2:
		return {"__v2": [v.x, v.y]}
	if v is Array:
		var a: Array = []
		for e in v:
			a.append(_orders_to_json(e))
		return a
	if v is Dictionary:
		var d: Dictionary = {}
		for k in v:
			d[k] = _orders_to_json(v[k])
		return d
	return v


static func _orders_from_json(v):
	if v is Dictionary:
		if v.has("__v2"):
			var xy: Array = v["__v2"]
			return Vector2(float(xy[0]), float(xy[1]))
		var d: Dictionary = {}
		for k in v:
			d[k] = _orders_from_json(v[k])
		return d
	if v is Array:
		var a: Array = []
		for e in v:
			a.append(_orders_from_json(e))
		return a
	return v


## Die Kennzahlen einer Runde, JE SPIELER — sonst liesse sich eine Wirkung keinem Zug zuordnen.
func _measure_state(game, pn: int) -> Dictionary:
	var sysc: Array = []
	var figs: Array = []
	var bombs: Array = []
	var prod: Array = []
	for _i in range(pn):
		sysc.append(0); figs.append(0); bombs.append(0); prod.append(0)
	for s in game.systems:
		var o: int = int(s.owner_id)
		if o >= 0 and o < pn:
			sysc[o] += 1
			figs[o] += int(s.fighter_count)
			bombs[o] += int(s.bomber_count)
			prod[o] += int(s.production_rate)
	for fl in game.fleets_in_transit:
		var fo: int = int(fl.owner_id)
		if fo >= 0 and fo < pn:
			figs[fo] += int(fl.fighter_count)
			bombs[fo] += int(fl.bomber_count)
	return {"turn": int(game.current_turn), "systems": sysc, "fighters": figs, "bombers": bombs,
		"production": prod}
