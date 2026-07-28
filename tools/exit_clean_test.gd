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

	if case == "app":
		game._quit_app()      # what the quit buttons and the window close button call
	else:
		quit(0)               # the same exit WITHOUT the unparking step
