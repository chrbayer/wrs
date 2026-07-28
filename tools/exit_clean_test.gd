extends SceneTree

## Quitting from a RUNNING game must not leak (UI-42).
##
## `await get_tree().create_timer(t).timeout` cannot be unparked: on quit the timer is torn down
## without ever firing, so the coroutine waiting on it is never resumed and everything its stack
## references stays alive. Reported from a real session as a wall of exit noise — leaked CanvasItem
## RIDs, twelve GL textures, shaped text and a font — none of which is really "a texture leak": they
## are what one suspended coroutine was still holding.
##
## The assertion cannot live inside this script: Godot prints the leak report at process exit, after
## the last line of GDScript has run. `run_checks.sh` therefore greps the OUTPUT of two runs:
##
##   --case=app  quits through `_quit_app()`, the path every quit button and the window close take.
##               Must be clean.
##   --case=parked_app / --case=parked_raw  the same pair, but with a wait LOOP genuinely parked on a
##               busy LLM slot — the case the first version of this test missed entirely.
##   --case=raw  quits the SceneTree directly, without that path. Must NOT be clean — that is the
##               positive control. Without it, a Godot version that stopped reporting leaks (or a
##               test that never got as far as starting a game) would look like a pass for ever.
##
## Run:  godot --headless --script res://tools/exit_clean_test.gd -- --case=app

func _init() -> void:
	var case := "app"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--case="):
			case = a.split("=")[1]

	var game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	for i in range(10):
		await process_frame

	# A real game: universe, star nodes with their labels, fog textures — and the AI turn loop, which
	# is what parks on a wait in the first place.
	game.player_count = 2
	game.system_count = 25
	game.last_setup_player_count = 2
	game._on_start_game_pressed()
	for i in range(30):
		await process_frame
	print("[exit] case=%s — %d stars, turn %d" % [case, game.systems.size(), game.current_turn])
	if game.systems.is_empty():
		print("[exit] RESULT FAIL — no game was started, the run proves nothing")
		quit(1)
		return

	# UI-42, second half: a wait LOOP that is genuinely parked. The first version of this test quit
	# with nothing waiting and passed even though every loop still re-parked itself on resume — the
	# guard has to be exercised, not just present. The slot stays busy for ever on purpose.
	var waiter := {"returned": false}
	if case.begins_with("parked"):
		game._llm_slot_busy[0] = true
		_park_a_waiter(game, waiter)
		for i in range(5):
			await process_frame
		# The marker has to be EARNED. Printing it unconditionally is how the first version of this
		# test managed to "cover" the parked case while nothing was ever parked: the game loop can
		# release the slot again, the loop then ends by itself, and quitting proves nothing.
		if waiter["returned"]:
			print("[exit] the waiter returned on its own — nothing was parked, this run proves nothing")
			quit(1)
			return
		print("[exit] a wait loop is parked on a busy LLM slot")

	if case.ends_with("app") or case == "app":
		game._quit_app()      # what the quit buttons and the window close button call
	else:
		quit(0)               # the same exit WITHOUT the unparking step


## Starts the acquire loop and leaves it waiting. Records whether it came back, so the caller can
## tell "parked" from "finished quietly".
func _park_a_waiter(game, waiter: Dictionary) -> void:
	await game._llm_infer_acquire(0)
	waiter["returned"] = true
