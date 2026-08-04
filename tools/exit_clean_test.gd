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
##   --case=raw  quits the SceneTree directly, without that path.
##
## ⚠ ToDo #94 — the positive control USED to be "--case=parked_raw must leak", and under Godot 4.7.1 it
## no longer does: quitting the tree directly reports nothing either, so the step failed for weeks and
## UI-42 sat unguarded. The obvious repair — hunt for some other scenario that still leaks — would buy a
## control that the next engine release can take away again, because it asserts a SIDE EFFECT.
##
## So the control now asserts the MECHANISM instead. `_quit_app()` does exactly three things before the
## tree comes down: set `_quitting`, cancel in-flight inference, and emit `process_frame` once so every
## parked waiter resumes and sees the flag. Whether that unparks anything is observable in-process,
## engine-independent, and is the actual claim UI-42 makes:
##
##   --case=unpark     run those three steps; the parked waiter MUST have returned.
##   --case=no-unpark  skip them and pump the same number of frames; it must STILL be parked.
##
## The second case is the real control: it fails if the waiter was never parked, if pumping frames alone
## releases it, or if `_stop_waiting()` stops depending on `_quitting` — the three ways this test could
## otherwise pass while proving nothing. The leak check on the `_quit_app()` path stays in run_checks.sh
## as a negative assertion; it just is not the control any more.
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
	if case.begins_with("parked") or case == "unpark" or case == "no-unpark":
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

	# ToDo #94 — the mechanism, asserted directly.
	#
	# ⚠ Two traps, both of which the first version of this block fell into and only the counter-check
	# exposed. (1) It COPIED what _quit_app() does instead of calling it, so a change to the real function
	# could not fail the test — it asserted a duplicate. It now calls _quit_app() and reads the result
	# before the tree actually comes down: process_frame.emit() resumes coroutines synchronously, and
	# get_tree().quit() only requests a quit at end of frame, so there is a window. (2) It pumped frames
	# afterwards, during which the game's own turn loop can release the slot — the waiter then returns for
	# a reason that has nothing to do with quitting, and the check passes while proving nothing. The slot
	# is now held busy across the step and verified afterwards.
	if case == "unpark" or case == "no-unpark":
		game._llm_slot_busy[0] = true      # hold it: only _quitting may end that wait
		if case == "unpark":
			game._quit_app()                # the REAL function, not a copy of its three lines
		else:
			process_frame.emit()            # the same resume, WITHOUT the quit path
		var freed: bool = waiter["returned"]
		var acquired: bool = bool(waiter.get("acquired", false))
		if case == "unpark" and not freed:
			print("[exit] RESULT FAIL — _quit_app() left the waiter parked; UI-42 is not being enforced")
			quit(1)
			return
		if case == "unpark" and acquired:
			print("[exit] RESULT FAIL — the waiter returned by ACQUIRING the slot, not by giving up on "
				+ "_quitting — the run says nothing about the quit path")
			quit(1)
			return
		if case == "no-unpark" and freed:
			print("[exit] RESULT FAIL — the waiter came back WITHOUT the quit path, so the check cannot "
				+ "tell the safeguard from a board where nothing would hang anyway")
			quit(1)
			return
		print("[exit] RESULT PASS — %s: returned=%s acquired=%s (as required)" % [case, str(freed), str(acquired)])
		quit(0)
		return

	if case.ends_with("app") or case == "app":
		game._quit_app()      # what the quit buttons and the window close button call
	else:
		quit(0)               # the same exit WITHOUT the unparking step


## Starts the acquire loop and leaves it waiting. Records whether it came back, so the caller can
## tell "parked" from "finished quietly".
func _park_a_waiter(game, waiter: Dictionary) -> void:
	# ⚠ The VALUE is the discriminator, not the fact of returning. _llm_infer_acquire() returns false
	# when it bailed out of _stop_waiting() — the UI-42 path — and true when it simply got the slot.
	# Quitting releases the slot too (cancel_inflight resumes the controller), so "it came back" alone
	# cannot tell the safeguard from an ordinary acquisition.
	var got: bool = await game._llm_infer_acquire(0)
	waiter["returned"] = true
	waiter["acquired"] = got
