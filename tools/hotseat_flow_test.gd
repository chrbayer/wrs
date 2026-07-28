extends SceneTree

## Hotseat turn flow (UI-43).
##
## Reported: "only one round can be played — in the second round the transition screen cannot be
## left". The transition screen is the handover between two humans, and its Continue button is the
## only way out of it. Two places HIDE that button (the AI-turn overlay and the multiplayer wait
## overlay) and nothing ever put it back: it survived on the scene's initial state alone. In a
## hotseat game with an AI slot that state is spent after the first AI turn, so from round two the
## screen came up with no way out at all — the game was over as a playable thing.
##
## The AI slot is what makes this test bite; two humans alone never hide the button and the bug is
## invisible. It also covers the FUT-46 hotseat chain (snapshot, restore, round resolution) end to
## end, which `CLAUDE.md` had listed as playtest-only — the real scene loads headlessly, so it is not.
##
## Run:  godot --headless --script res://tools/hotseat_flow_test.gd

const ROUNDS := 3

var _fails: Array[String] = []


func _init() -> void:
	var game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	for i in range(6):
		await process_frame

	# Two humans AND an AI: the combination the report was made on.
	game.player_count = 3
	game.system_count = 18
	game.last_setup_player_count = 3
	game.last_setup_configs = [
		{"is_ai": false, "tactic": Player.AiTactic.NONE, "name": "A", "persona": ""},
		{"is_ai": false, "tactic": Player.AiTactic.NONE, "name": "B", "persona": ""},
		{"is_ai": true, "tactic": Player.AiTactic.BALANCED, "name": "", "persona": ""},
	]
	game._start_game(game.last_setup_configs)
	for i in range(10):
		await process_frame
	if not game._is_hotseat():
		_fail("this is not a hotseat game — the test would prove nothing")
	if game.systems.is_empty():
		_fail("no universe was generated")

	var seen_turns: Array[int] = []
	for human_turn in range(ROUNDS * 2):
		# Every human turn starts on the transition screen, and it must be leavable.
		if not game.transition_screen.visible:
			_fail("turn %d: no handover screen between two humans" % human_turn)
		elif not game.continue_button.visible:
			_fail("turn %d (round %d): the transition screen has no visible Continue button — there "
				% [human_turn, game.current_turn] + "is no way out of it")
			break
		elif game.continue_button.disabled:
			_fail("turn %d: the Continue button is disabled" % human_turn)
			break
		game._on_continue_pressed()
		for i in range(4):
			await process_frame
		if game.transition_screen.visible:
			_fail("turn %d: pressing Continue did not leave the transition screen" % human_turn)
			break
		if not seen_turns.has(game.current_turn):
			seen_turns.append(game.current_turn)
		game._on_end_turn_pressed()
		for i in range(20):
			await process_frame

	# The rounds have to actually ADVANCE — a game stuck on round 1 would otherwise pass every check
	# above by never getting anywhere.
	if seen_turns.size() < ROUNDS:
		_fail("only reached rounds %s — expected %d distinct rounds" % [seen_turns, ROUNDS])
	else:
		print("[hot] played rounds %s with two humans and an AI" % [seen_turns])

	var ok := _fails.is_empty()
	print("[hot] RESULT %s — the handover screen stays leavable round after round%s" % [
		"PASS" if ok else "FAIL", "" if ok else " (%d check(s) failed)" % _fails.size()])
	game._quit_app()
	quit(0 if ok else 1)


func _fail(msg: String) -> void:
	_fails.append(msg)
	print("[hot]   FAIL ", msg)
