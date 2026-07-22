extends SceneTree

## Save/load regression test (RS-18) — run with:
##     godot --headless --script res://tools/save_load_test.gd
##
## Guards the rule that a saved game resumes with the module set it was PLAYED with, not with whatever
## the setup screen currently holds. The bug this was written for (fixed 2026-07-22) left 9 of 12 toggles
## taking the screen's values, so a CLASSIC save resumed as FULL.
##
## SCOPE — read before trusting a PASS: headless has no UI nodes, so `_start_game_from_state` aborts
## partway (harmless SCRIPT ERRORs about null nodes) BEFORE reaching its closing `_finalize_ruleset()`.
## The test therefore calls that step itself, reproducing the real path's last action. What is verified is
## the settings RESTORE plus its interaction with the finalize — not the whole windowed load path. Without
## this explicit step the test would pass against broken code too (it did, once).

const SLOT := "_regression_rs18"

func _init() -> void:
	var game: Node = load("res://scenes/main.tscn").instantiate()
	game.player_count = 2
	game.system_count = 14
	game.game_galaxy_size = "small"
	# A deliberately non-default set: two modules that ship OFF are switched ON here and seven that ship
	# ON are switched OFF, so neither "all true" nor "engine defaults" can pass by accident.
	game.game_rebels_enabled    = true
	game.game_marauders_enabled = false
	game.game_contested_enabled = true      # engine default: false
	game.game_diplomacy_enabled = true
	game.game_allied_victory    = true      # engine default: false
	game.game_stations_enabled  = false
	game.game_shields_enabled   = false
	game.game_raid_enabled      = false
	game.game_patrols_enabled   = false
	game.game_intercept_enabled = false
	game.game_carriers_enabled  = false
	root.add_child(game)

	seed(4242)
	game._game_seed = 4242
	game._start_game([{"is_ai": true, "tactic": Player.AiTactic.BALANCED, "name": ""},
					  {"is_ai": true, "tactic": Player.AiTactic.RUSH, "name": ""}])
	var saved: Dictionary = game.game_ruleset.to_dict()
	print("[save] ruleset at save time: ", saved)
	game.save_game(SLOT)

	# The real failure mode: the setup screen now holds a different configuration.
	game.game_marauders_enabled = true
	game.game_contested_enabled = false
	game.game_allied_victory    = false
	game.game_stations_enabled  = true
	game.game_shields_enabled   = true
	game.game_raid_enabled      = true
	game.game_patrols_enabled   = true
	game.game_intercept_enabled = true
	game.game_carriers_enabled  = true
	print("[save] setup screen switched to FULL, now loading")

	var loaded_ok: bool = game.load_game(SLOT)
	game._finalize_ruleset()   # see SCOPE above
	var loaded: Dictionary = game.game_ruleset.to_dict()
	print("[save] ruleset after load: ", loaded)

	var mismatches: Array[String] = []
	for k in saved:
		if saved[k] != loaded.get(k, null):
			mismatches.append("%s saved=%s loaded=%s" % [k, saved[k], loaded.get(k, null)])
	var ok: bool = loaded_ok and mismatches.is_empty()
	if not loaded_ok:
		print("[save] load_game returned false")
	for m in mismatches:
		print("[save]   MISMATCH ", m)
	print("[save] RESULT %s — %d/%d module toggles survived the round trip" % [
		"PASS" if ok else "FAIL", saved.size() - mismatches.size(), saved.size()])

	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://saves/%s.json" % SLOT))
	# Tear the game node down explicitly. Left to the SceneTree's own teardown, freeing a fully built
	# main.tscn (timers, HTTPRequest children) aborts the process on exit — the PASS would be printed and
	# the exit code would still be 134, which is useless to a CI-style runner.
	root.remove_child(game)
	game.free()
	quit(0 if ok else 1)
