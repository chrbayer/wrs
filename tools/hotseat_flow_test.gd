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

	# ── 2. Restore fidelity across the handover (TR-10 / FUT-46 H3), the half of #8 that the round
	#      loop above does NOT assert. A human acts, and their changes are applied OPTIMISTICALLY so
	#      they see them; at the handover the start-of-round state is restored, so the NEXT human
	#      decides on the same world. The orders themselves are collected and re-applied when the
	#      round resolves — if that collection ever misses an action, the action is simply gone, and
	#      nothing in the game says so.
	await _play_to_human(game, 0)
	var src: StarSystem = _own_star_with_ships(game, 0)
	var dst: StarSystem = _other_star(game, src)
	if src == null or dst == null:
		_fail("no usable source/target star for the order test")
	else:
		var garrison_before: int = src.fighter_count
		var fleets_before: int = game.fleets_in_transit.size()
		# A standing order too: the restore keeps `standing_orders` deliberately, being configuration
		# rather than a move — assert that, or a future "restore everything" would silently drop it.
		# The real dict shape (main.gd:464) — a hand-invented one would error inside the standing-order
		# execution and quietly hollow out everything measured after it. It sits on ANOTHER star on
		# purpose: pointed at `src`, its own fleet would satisfy the "was the send re-applied?" check
		# below and hide a lost order (which is exactly what the first version of this test did).
		var so_src: StarSystem = _another_own_star(game, 0, src)
		if so_src != null:
			game.standing_orders[0] = [{"source_id": so_src.system_id, "target_id": dst.system_id,
				"fighter_garrison": 5, "bomber_garrison": 0, "split_send": false}]
		# The REAL path a player takes: pick source and target, then "send all".
		game._start_send_fleet(src, dst)
		await process_frame
		game._on_send_all_confirmed()
		await process_frame
		# Positive control: without the optimistic apply the restore check below proves nothing.
		if src.fighter_count >= garrison_before or game.fleets_in_transit.size() <= fleets_before:
			_fail("the send did not take effect at all — the restore check would be vacuous")
		game._on_end_turn_pressed()
		for i in range(10):
			await process_frame
		# The next human must see the START-OF-ROUND world.
		if src.fighter_count != garrison_before:
			_fail("after the handover the star still shows %d fighters, not the start-of-round %d — "
				% [src.fighter_count, garrison_before] + "the next human sees the previous one's move")
		var still_flying := 0
		for f in game.fleets_in_transit:
			if f.owner_id == 0:
				still_flying += 1
		if still_flying > 0:
			_fail("%d fleet(s) of the acting player survived the handover" % still_flying)
		if so_src != null and (not game.standing_orders.has(0) \
				or (game.standing_orders[0] as Array).is_empty()):
			_fail("the standing order was wiped by the restore — it is configuration, not a move")
		# … and when the round resolves, the collected order must actually be applied.
		await _finish_round(game)
		var applied := false
		for f in game.fleets_in_transit:
			if f.owner_id == 0 and f.source_system_id == src.system_id \
					and f.target_system_id == dst.system_id:
				applied = true
		if not applied and src.fighter_count >= garrison_before:
			_fail("the collected send order was never re-applied — the move was silently lost")

	# ── 3. A GIFT is a send to an ALLIED star. It travels the same order path, but the re-apply runs
	#      through `apply_human_orders`, which VALIDATES against the restored state — an alliance that
	#      the validation does not see would turn the gift into a rejected order, and again silently.
	await _play_to_human(game, 0)
	var gsrc: StarSystem = _own_star_with_ships(game, 0)
	var ally_star: StarSystem = _star_of_owner(game, 1)
	if gsrc == null or ally_star == null:
		_fail("no source/allied star for the gift test")
	else:
		game.alliances = [{"id": "al_test", "player_a": 0, "player_b": 1, "status": "active",
			"terminated_by": -1, "termination_turn": -1, "notice_rounds": 3, "formed_turn": 1}]
		var gift_before: int = gsrc.fighter_count
		game._start_send_fleet(gsrc, ally_star)
		await process_frame
		game._on_send_all_confirmed()
		await process_frame
		if gsrc.fighter_count >= gift_before:
			_fail("the gift send did not take effect — its restore check would be vacuous")
		game._on_end_turn_pressed()
		for i in range(10):
			await process_frame
		if gsrc.fighter_count != gift_before:
			_fail("the gift survived the handover instead of being restored away")
		await _finish_round(game)
		var gift_flying := false
		for f in game.fleets_in_transit:
			if f.owner_id == 0 and f.target_system_id == ally_star.system_id:
				gift_flying = true
		if not gift_flying and gsrc.fighter_count >= gift_before:
			_fail("the gift order was dropped at resolution — a gift to an ally is a legal order")

	# ── 4. SC-27: BOTH humans keep a statistics history. The hotseat restore rewinds the world at
	#      every handover, and the statistics series were being rewound with it — so the human whose
	#      turn ends with a restore (everyone except the last) lost the point they had just recorded,
	#      every single round. Reported from a round-6 game: the first player's history was empty
	#      while the second player's was complete. The asymmetry IS the signature, so the check
	#      compares the two rather than just asking for "some" history.
	var hist: Dictionary = game._stats_history
	var n0: int = (hist.get(0, []) as Array).size()
	var n1: int = (hist.get(1, []) as Array).size()
	if n1 == 0:
		_fail("neither human recorded any history — this check proves nothing about the first one")
	elif n0 == 0:
		_fail("the FIRST human has no history at all after %d rounds while the second has %d points — "
			% [game.current_turn, n1] + "the handover restore is throwing their record away")
	elif n0 < n1 - 1:
		_fail("history is lopsided: player 0 has %d points, player 1 has %d" % [n0, n1])
	else:
		print("[hot] history kept for both humans: %d and %d points" % [n0, n1])

	var ok := _fails.is_empty()
	print("[hot] RESULT %s — handover leavable, start-of-round restored, orders survive%s" % [
		"PASS" if ok else "FAIL", "" if ok else " (%d check(s) failed)" % _fails.size()])
	game._quit_app()
	quit(0 if ok else 1)


## Leaves the handover screen until `pid` is the acting human (skipping AI slots, which resolve on
## their own). Gives up rather than looping for ever if the flow is stuck.
func _play_to_human(game, pid: int) -> void:
	for guard in range(12):
		if game.current_player == pid and not game.players[pid].is_ai:
			if game.transition_screen.visible:
				game._on_continue_pressed()
				for i in range(3):
					await process_frame
			return
		if game.transition_screen.visible:
			game._on_continue_pressed()
			for i in range(3):
				await process_frame
		game._on_end_turn_pressed()
		for i in range(20):
			await process_frame
	_fail("never reached player %d — the turn flow is stuck" % pid)


## Ends the remaining human turns of this round so it resolves.
func _finish_round(game) -> void:
	var turn_before: int = game.current_turn
	for guard in range(8):
		if game.current_turn != turn_before:
			return
		if game.transition_screen.visible:
			game._on_continue_pressed()
			for i in range(3):
				await process_frame
		game._on_end_turn_pressed()
		for i in range(20):
			await process_frame
	_fail("the round never resolved")


## A second own star, so a standing order can be placed where it cannot be mistaken for the send.
func _another_own_star(game, pid: int, exclude: StarSystem) -> StarSystem:
	for sys in game.systems:
		if sys.owner_id == pid and sys != exclude and sys.fighter_count > 1:
			return sys
	return null


func _own_star_with_ships(game, pid: int) -> StarSystem:
	for sys in game.systems:
		if sys.owner_id == pid and sys.fighter_count > 1:
			return sys
	return null


func _star_of_owner(game, pid: int) -> StarSystem:
	for sys in game.systems:
		if sys.owner_id == pid:
			return sys
	return null


func _other_star(game, src: StarSystem) -> StarSystem:
	for sys in game.systems:
		if sys != src:
			return sys
	return null


func _fail(msg: String) -> void:
	_fails.append(msg)
	print("[hot]   FAIL ", msg)
