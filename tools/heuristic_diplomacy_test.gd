extends SceneTree

## ToDo #137 — the heuristic AI decides about alliances from the SAME figures the prompt argues with.
##
## Until now it asked "do I hold no pact AND know an enemy?", which is permanently true from the first
## scout onward and therefore decided nothing, and it chose partners by shared enemies and STRENGTH —
## close to the opposite of what FUT-49 §7 concludes. What it lacked is exactly what the LLM side spent
## this whole branch learning: fronts, threats, and "this pact is now holding me back".
##
## Run: godot --headless --script res://tools/heuristic_diplomacy_test.gd

var _fails: Array[String] = []


func _init() -> void:
	_check_wanting_a_pact_follows_the_pressure_not_a_constant()
	_check_partner_choice_obeys_the_engine_rule()
	_check_partner_choice_prefers_the_border_that_ties_me_down()
	_check_a_scouted_player_is_not_an_enemy()
	_check_terminate_when_the_pact_only_hinders()
	_check_the_hold_is_a_reason_to_STAY()
	_check_the_hindrance_reasons_are_persona_gated()
	_check_persona_shapes_wanting_and_choosing()
	_check_every_cause_is_graded_not_just_the_fronts()
	_check_entry_does_not_sign_what_exit_would_break()
	_check_entry_checks_EVERY_leaving_reason()
	_check_a_big_FLEET_is_not_a_reason_to_leave()
	_check_recency_vetoes_and_memory_only_discounts()
	_check_a_record_lowers_the_bar_but_does_not_trigger()
	_check_the_share_reads_a_REAL_system_object()
	_check_the_terminate_action_carries_its_reason()
	_check_a_lead_must_be_real_and_new()
	_check_the_builder_writes_the_baseline()
	_check_the_cancel_action_carries_its_reason()
	if _fails.is_empty():
		print("[hdip] RESULT PASS — fronts, threats and the hindrance reasons reach the heuristic")
		quit(0)
		return
	for f in _fails:
		print("[hdip] FAIL — %s" % f)
	print("[hdip] RESULT FAIL")
	quit(1)


## `owners` gives one known system per entry; `mine` how many systems I hold. Positions are laid out so
## every known system is inside MAX_SYSTEM_DISTANCE of mine — otherwise nobody borders anybody and the
## fixtures would all read "no fronts" for the wrong reason.
## ⚠ `far` matters more than it looks: MAX_SYSTEM_DISTANCE is 250, so a fixture that puts every known
## system within a hundred units makes EVERY player border every other one — `frees` is then equal for all
## candidates and the tie-break decides, which is how the first run of this test failed while the code was
## right. Owners listed in `far` are placed out of reach and border nobody.
## ⚠ `my_xs`/`xs` exist because `frees` can only DIFFER between candidates when my own systems are spread
## out: within MAX_SYSTEM_DISTANCE every known system borders every one of mine, so a clustered fixture
## gives each candidate the same width and the tie-break decides. That is how counter-check B came back
## empty — the legality rule could be deleted without the test noticing, because the barred candidate was
## never going to be picked anyway.
func _state(mine: int, owners: Array, allies: Array = [], dom: float = 1.2,
		far: Array = [], my_xs: Array = [], xs: Array = []) -> Dictionary:
	var owned: Array = []
	for i in range(mine):
		var mx: float = float(my_xs[i]) if i < my_xs.size() else float(i * 5)
		owned.append({"position": Vector2(mx, 0), "owner_id": 0, "fighter_count": 10,
			"bomber_count": 0, "system_id": 100 + i})
	var known: Array = []
	for k in range(owners.size()):
		var x: float = 900.0 if int(owners[k]) in far else (60.0 + k * 5.0)
		if k < xs.size():
			x = float(xs[k])
		known.append({"position": Vector2(x, 0), "owner_id": int(owners[k]),
			"fighter_count": 10, "bomber_count": 0, "system_id": 200 + k})
	var infos: Array = []
	for i in range(5):
		infos.append({"id": i, "is_eliminated": false})
	return {
		"player_id": 0, "tactic": Player.AiTactic.BALANCED, "current_turn": 30,
		"owned_systems": owned, "known_systems": known, "my_fleets": [],
		"alliances": allies, "negotiations": [], "players_info": infos,
		"own_dominance": dom, "allied_victory": true, "ruleset": Ruleset.new(),
		"new_ai_state": {"alliance_cooldowns": {}, "attacker_history": {}},
	}


func _want(st: Dictionary) -> bool:
	return AiController._evaluate_alliance_want(st, Player.AiTactic.BALANCED)


## The old condition was a constant. The new one has to answer differently on different boards.
func _check_wanting_a_pact_follows_the_pressure_not_a_constant() -> void:
	var two_fronts := _state(2, [1, 2, -1])
	if not _want(two_fronts):
		_fails.append("pressed on two fronts and the AI does not want a pact")
	var calm := _state(3, [1, -1, -1], [], 1.4)
	if _want(calm):
		_fails.append("one front, room to grow, ahead on power — the AI still wants a pact; the rule is "
			+ "still a constant")
	var fenced := _state(2, [1, 1], [], 1.4)
	if not _want(fenced):
		_fails.append("no room left to grow and the AI does not want a pact")
	var weak := _state(2, [1, -1], [], 0.7)
	if not _want(weak):
		_fails.append("below average power and the AI does not want a pact")
	var alone := _state(1, [], [], 0.5)
	if _want(alone):
		_fails.append("wants a pact although no one borders it — there is no front to close")


## The legality filter has to be the ENGINE's rule, not a private copy of half of it.
func _check_partner_choice_obeys_the_engine_rule() -> void:
	# p0-p1 and p1-p2 active: p2 is in my bloc through the chain, so it must not be offered.
	var chain: Array = [
		{"id": "a0", "player_a": 0, "player_b": 1, "status": "active"},
		{"id": "a1", "player_a": 1, "player_b": 2, "status": "active"}]
	# p2 is deliberately the MOST attractive candidate — it borders two of my three systems where p3
	# borders one — so only the legality rule can keep it out. Without that the fixture proves nothing.
	var st := _state(3, [2, 2, 3], chain, 1.2, [], [0, 500, 1000], [0, 500, 1000])
	var pick: int = AiController._choose_alliance_partner(st, Player.AiTactic.BALANCED)
	if pick == 2:
		_fails.append("proposed to a player already inside my own bloc (reached through p1) — the #45 "
			+ "shape: the engine logs negotiation_blocked and drops it")
	# ...and with BOTH sides bound it is a merger, barred since #131.
	var merge: Array = [
		{"id": "a0", "player_a": 0, "player_b": 1, "status": "active"},
		{"id": "a1", "player_a": 2, "player_b": 3, "status": "active"}]
	var st2 := _state(2, [1, 2, 3], merge)
	var pick2: int = AiController._choose_alliance_partner(st2, Player.AiTactic.BALANCED)
	if pick2 == 2 or pick2 == 3:
		_fails.append("proposed a bloc-to-bloc merger (p%d) — barred since #131" % pick2)


## Ally with the neighbour whose territory you do NOT want: the pact is worth the garrisons it frees.
func _check_partner_choice_prefers_the_border_that_ties_me_down() -> void:
	# p1 borders me along two of my systems, p2 along one. p1 is the better partner.
	# ⚠ Two neutrals, or #149 refuses every candidate: with no unclaimed star in reach, allying with my
	# only border would fence me in, and that is a leaving reason — so entry declines it. Correct, but it
	# makes the fixture unable to say anything about border width.
	var st := _state(2, [1, 1, 2, -1, -1], [], 1.2, [2])
	var pick: int = AiController._choose_alliance_partner(st, Player.AiTactic.BALANCED)
	if pick != 1:
		_fails.append("picked p%d over the neighbour that ties down more of my systems (p1) — the old "
			% pick + "score counted shared enemies and preferred the STRONGER partner")


## ⚠ Merely having seen someone is not hostility. The old filter excluded every scouted player, so the
## heuristic could only ever propose blind — the opposite of the rule the LLM side follows.
func _check_a_scouted_player_is_not_an_enemy() -> void:
	var st := _state(2, [1, 1, 2])
	if AiController._choose_alliance_partner(st, Player.AiTactic.BALANCED) < 0:
		_fails.append("no partner at all although two neighbours are known — visibility is being read "
			+ "as enmity")
	# ...but someone who actually attacked me is refused.
	var hostile := _state(2, [1, 1, 2])
	hostile["new_ai_state"]["attacker_history"] = {1: 3}
	var pick: int = AiController._choose_alliance_partner(hostile, Player.AiTactic.BALANCED)
	if pick == 1:
		_fails.append("proposed to a player that has attacked me three times")


func _check_terminate_when_the_pact_only_hinders() -> void:
	var al: Array = [{"id": "a0", "player_a": 0, "player_b": 1, "status": "active", "formed_turn": 2}]
	# (1) the ally outgrew me in SYSTEMS: 6 of theirs against 4 of mine is 1.5x.
	# ⚠ ToDo #159 — the board is DOUBLE what it was (was 3:2). Same ratio, but `ALLY_LEAD_MIN_GAP` now
	# also demands an absolute lead, and 3:2 is one system. Every fixture below that states a ratio had
	# to grow for the same reason; where a board was left small, that is the assertion.
	var ahead := _state(4, [1, 1, 1, 1, 1, 1], al)
	if not AiController._evaluate_terminate_alliance(ahead, 1):
		_fails.append("the ally holds 1.5x my systems and the pact is kept — it is not a shield any "
			+ "more, it is the player I have to beat")
	# (3) a weaker rival is free while the ally runs away with it.
	var alt := _state(4, [1, 1, 1, 1, 1, 1, 2], al)
	if not AiController._evaluate_terminate_alliance(alt, 1):
		_fails.append("a weaker free rival exists beside an overmighty ally and the pact is kept")
	# ⚠ Control: an ally NO bigger than me, room left, no alternative — nothing to argue.
	var calm := _state(3, [1, -1], al)
	if AiController._evaluate_terminate_alliance(calm, 1):
		_fails.append("terminated a pact with a smaller ally on an open board — the reasons fire on "
			+ "everything")


## ⚠ And the hold (#132) has to work the other way: a bloc two turns from paying out must not be broken.
## Without this the heuristic would throw away its own victory, having no other way to know one is coming.
func _check_the_hold_is_a_reason_to_STAY() -> void:
	# ⚠ ToDo #158 — the board carries PRODUCTION and a victory condition now, because the clause asks
	# `AllianceRules.bloc_share()`. It used to count SYSTEMS over the player-owned ones it could see and
	# compare them against a hard-coded `0.6` — two errors that both made a shared win look nearer than it
	# was, in the one clause that overrides every reason to leave.
	#
	# p1 holds 6 systems to my 4 = 1.5x, so reason (1) always WANTS to fire; the only question on every
	# board below is whether the hold clause holds it back. All neutrals sit out of reach, so the front
	# situation is identical everywhere and the denominator is the single variable.
	# ⚠ ToDo #159 — 6:4 rather than the old 3:2: `ALLY_LEAD_MIN_GAP` now also wants an absolute lead of
	# two systems, and at 3:2 nothing would fire at all, which would make every assertion here vacuous.
	var board := func(neutrals: int, mode: String, formed: int = 28) -> Dictionary:
		var al: Array = [{"id": "a0", "player_a": 0, "player_b": 1, "status": "active",
			"formed_turn": formed}]
		var st := _state(4, [1, 1, 1, 1, 1, 1, 2], al)
		st["victory_condition"] = mode
		for sys in st["owned_systems"]:
			sys["production_rate"] = 3
		for k in st["known_systems"]:
			k["production_rate"] = 3
		for i in range(neutrals):
			st["known_systems"].append({"position": Vector2(900, 0), "owner_id": -1,
				"fighter_count": 0, "bomber_count": 0, "system_id": 400 + i, "production_rate": 3})
		return st

	# a) 30 of 33 production = 91 %, past dom60, pact two turns old: the win is real, do not throw it away.
	if AiController._terminate_reason(board.call(0, "dom60"), 1) != "":
		_fails.append("broke a pact that is inside the hold window with the bloc already over the "
			+ "threshold — it was two turns from a shared win")

	# b) ⚠ THE THRESHOLD MUST FOLLOW THE MODE. Three neutrals take the bloc to 30 of 42 = 71 %: still past
	# dom60, but short of dom75. The old hard-coded 0.6 answered "stay" to both, so under a dom75 ruleset
	# the heuristic protected a win that was fifteen points away.
	if AiController._terminate_reason(board.call(3, "dom60"), 1) != "":
		_fails.append("71 %% is past the dom60 line and the pact was dropped anyway")
	if AiController._terminate_reason(board.call(3, "dom75"), 1) == "":
		_fails.append("held a pact at 71 %% under dom75, where the bar is 75 %% — the hold clause is not "
			+ "reading the victory condition, it is using a fixed 0.6")

	# c) ⚠ THE NEUTRALS MUST COUNT. Seventeen unclaimed stars put the same bloc at 30 of 84 = 36 %, nowhere
	# near any threshold. Counting only empire systems this board still reads 91 %, and the clause would
	# suppress every reason to leave for the first five turns of every early-game pact.
	var far_off: String = AiController._terminate_reason(board.call(17, "dom60"), 1)
	if far_off != "outgrows_me":
		_fails.append("at 36 %% of visible production the hold clause still fired (got '%s') — unclaimed "
			% far_off + "systems are being dropped from the denominator")

	# d) ⚠ Control: past the hold window the ordinary reasons fire again, or "never break anything" would
	# satisfy (a) and (b) on its own.
	if AiController._terminate_reason(board.call(0, "dom60", 2), 1) == "":
		_fails.append("control failed — past the hold the ordinary reasons no longer fire either, so "
			+ "the check above proves nothing about the hold")

	# e) ⚠ Control: a conquest game has no share threshold, so the clause can never fire.
	if AiController._terminate_reason(board.call(0, "conquest"), 1) == "":
		_fails.append("a shared win was protected in a conquest game, where there is none")


## ⚠ A reason to leave is not a reason for EVERY character to leave.
##
## This assertion was MISSING from the first version, and the MP scenario caught what it could not:
## heuristic FORTRESS stopped accepting alliances because it broke them the turn after signing — the new
## hindrance reasons fired for every persona. AL-69 says FORTRESS is loyal; the unit test said nothing,
## because it only ever drove BALANCED.
func _check_the_hindrance_reasons_are_persona_gated() -> void:
	var al: Array = [{"id": "a0", "player_a": 0, "player_b": 1, "status": "active", "formed_turn": 2}]
	# The ally holds 1.5x my systems — reason (1), which BALANCED acts on.
	# ⚠ ToDo #151 — the two -1 stars keep reason (2) OUT of this board. It was dead code when this
	# test was written (it asked `border.is_empty()`, which is false whenever you border your own
	# ally), so every fixture here happened to be a fenced-in board and stopped testing its own
	# subject the moment the rule came alive.
	var st := _state(4, [1, 1, 1, 1, 1, 1, -1, -1], al)
	st["allied_victory"] = false   # keep the endgame branch out of it: 5 players are alive
	for t in [Player.AiTactic.BALANCED, Player.AiTactic.ECONOMY, Player.AiTactic.FORTRESS]:
		st["tactic"] = t
		var leaves: bool = AiController._evaluate_terminate_alliance(st, 1)
		match t:
			Player.AiTactic.BALANCED:
				if not leaves:
					_fails.append("BALANCED did not act on a 1.5x lead — it is the most willing persona")
			Player.AiTactic.ECONOMY:
				if leaves:
					_fails.append("ECONOMY left on a 1.5x lead — its bar is 1.6x")
			Player.AiTactic.FORTRESS:
				# ⚠ ToDo #150 — at 1.5x the fortress DOES leave: AL-62 self-protection, asserted by name in
				# al69_test. This assertion previously demanded the opposite, from my own misreading that
				# "loyal" meant "never over size". Loyal means it does not betray OPPORTUNISTICALLY.
				if not leaves:
					_fails.append("FORTRESS kept an ally at 1.5x — that is its AL-62 self-protection "
						+ "threshold and al69_test names it")
	# ⚠ The case that SEPARATES them: 1.33x is past BALANCED (1.25) but under FORTRESS (1.5).
	var mid := _state(6, [1, 1, 1, 1, 1, 1, 1, 1, -1, -1], al)
	mid["allied_victory"] = false
	mid["tactic"] = Player.AiTactic.BALANCED
	if not AiController._evaluate_terminate_alliance(mid, 1):
		_fails.append("BALANCED kept an ally at 1.33x — above its 1.25 bar")
	mid["tactic"] = Player.AiTactic.FORTRESS
	if AiController._evaluate_terminate_alliance(mid, 1):
		_fails.append("FORTRESS left at 1.33x — below its 1.5 bar, so the two personas have the same "
			+ "threshold after all")

	# ...and ECONOMY does act once the lead is clear (1.6x+), or "never leaves" would satisfy the above.
	var wide := _state(2, [1, 1, 1, 1, -1, -1], al)
	wide["allied_victory"] = false
	wide["tactic"] = Player.AiTactic.ECONOMY
	if not AiController._evaluate_terminate_alliance(wide, 1):
		_fails.append("ECONOMY did not act on a 2.0x lead either — the gate is a blanket refusal")


## ToDo #141 — the persona has to reach WANTING and CHOOSING, not only leaving.
##
## ⚠ Until now a fortress, a merchant and an opportunist wanted a pact under identical conditions and
## picked the same partner: `tactic` was a parameter _choose_alliance_partner never read. On the LLM side
## the figures stay identical for every persona BECAUSE the model interprets them (§7.13). A heuristic has
## no interpreter — the persona lives in the thresholds or it does not exist.
func _check_persona_shapes_wanting_and_choosing() -> void:
	# One pressed border, room still free, ahead on power.
	var one_front := _state(3, [1, -1, -1], [], 1.4)
	for t in [Player.AiTactic.FORTRESS, Player.AiTactic.BALANCED, Player.AiTactic.ECONOMY]:
		one_front["tactic"] = t
		var wants: bool = AiController._evaluate_alliance_want(one_front, t)
		if t == Player.AiTactic.FORTRESS and not wants:
			_fails.append("FORTRESS does not want a pact at one pressed border — buying a safe flank is "
				+ "the whole point for it")
		if t != Player.AiTactic.FORTRESS and wants:
			_fails.append("a non-defensive persona wants a pact on one front with room to spare")
	# Two fronts, PLENTY of room, ahead: BALANCED yes, ECONOMY still no (it waits for growth to stop).
	# ⚠ Three free stars, not one — with a single one left ECONOMY reacts to the room and the fixture would
	# no longer isolate the fronts. That is exactly how this assertion started failing once the growth-room
	# threshold became a threshold instead of "== 0".
	var two := _state(3, [1, 2, -1, -1, -1], [], 1.4)
	two["tactic"] = Player.AiTactic.BALANCED
	if not AiController._evaluate_alliance_want(two, Player.AiTactic.BALANCED):
		_fails.append("BALANCED ignores the two-front problem")
	two["tactic"] = Player.AiTactic.ECONOMY
	if AiController._evaluate_alliance_want(two, Player.AiTactic.ECONOMY):
		_fails.append("ECONOMY allies on two fronts while still growing and ahead — it is the pragmatic "
			+ "one, not the anxious one")

	# Partner choice: p1 borders two of my systems but is weak; p2 borders one and is strong.
	var st := _state(3, [1, 1, 2, -1], [], 1.2, [], [0, 500, 1000], [0, 500, 1000, 20])
	for k in st["known_systems"]:
		if int(k["owner_id"]) == 2:
			k["fighter_count"] = 90     # p2 is the powerful neighbour
	st["tactic"] = Player.AiTactic.FORTRESS
	if AiController._choose_alliance_partner(st, Player.AiTactic.FORTRESS) != 2:
		_fails.append("FORTRESS did not pick the STRONGEST neighbour — a powerful ally is the better shield")
	st["tactic"] = Player.AiTactic.BALANCED
	if AiController._choose_alliance_partner(st, Player.AiTactic.BALANCED) != 1:
		_fails.append("BALANCED did not pick the widest border — that is the freed-attention reading")


## ⚠ A partner that attacked us BEFORE the pact lowers the bar; it does not trigger a walk-out.
## AL-21 forbids allies from attacking each other, so attacker_history can only hold pre-alliance attacks —
## treating them as a grievance would make every pact with a former enemy pointless the moment it is signed,
## and a former enemy is exactly who a pact is most worth having with.
func _check_a_record_lowers_the_bar_but_does_not_trigger() -> void:
	var al: Array = [{"id": "a0", "player_a": 0, "player_b": 1, "status": "active", "formed_turn": 2}]
	# Level partner, 3 against 3: below every bar, so a record ALONE must not end the pact.
	var level := _state(3, [1, 1, 1, -1, -1], al)
	level["allied_victory"] = false
	level["tactic"] = Player.AiTactic.BALANCED
	level["new_ai_state"]["attacker_history"] = {1: 4}
	if AiController._evaluate_terminate_alliance(level, 1):
		_fails.append("terminated purely because the partner attacked before the pact — AL-21 means that "
			+ "can only be pre-alliance history, and a former enemy is the point of a pact")

	# ⚠ ToDo #142 — the DISCOUNT is graded too. BALANCED holds a grudge (x0.8, floored at 1.1), ECONOMY is
	# pragmatic about it (x0.92). Each persona gets a board that sits between its two bars, so the check
	# fails if the factors are ever made equal again.
	# BALANCED: bar 1.25, with a record 1.1. Fourteen systems against twelve is 1.17 — between the two.
	# ⚠ ToDo #159 — this board was 7:6 and had to DOUBLE, and that is worth stating rather than hiding:
	# with `ALLY_LEAD_MIN_GAP = 2` the discounted band 1.1-1.25 only opens from nine own systems upward.
	# On the `small` map the sim measures, a player that large is already dominant, so the BALANCED grudge
	# is effectively unreachable there. It stays live on medium and large. Measured consequence: see
	# docs/sim-runs/lead-basis-160.
	var b := _state(12, [1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, -1, -1], al)
	b["allied_victory"] = false
	b["tactic"] = Player.AiTactic.BALANCED
	if AiController._evaluate_terminate_alliance(b, 1):
		_fails.append("control failed — BALANCED left at 1.17x WITHOUT a record, so the record proves nothing")
	b["new_ai_state"]["attacker_history"] = {1: 2}
	if not AiController._evaluate_terminate_alliance(b, 1):
		_fails.append("BALANCED`s bar did not drop with the record — 1.17x should clear the floored 1.1")
	# ECONOMY: bar 1.6, with a record 1.47. Six against four is 1.5 — between the two.
	var e := _state(4, [1, 1, 1, 1, 1, 1, -1, -1], al)
	e["allied_victory"] = false
	e["tactic"] = Player.AiTactic.ECONOMY
	if AiController._evaluate_terminate_alliance(e, 1):
		_fails.append("control failed — ECONOMY left at 1.5x WITHOUT a record")
	e["new_ai_state"]["attacker_history"] = {1: 2}
	if not AiController._evaluate_terminate_alliance(e, 1):
		_fails.append("ECONOMY`s bar did not drop with the record — 1.5x should clear 1.6*0.92")
	# ⚠ ...and the grudge must be MILDER for ECONOMY. The board has to sit between the two discounted bars
	# or the assertion is vacuous: 1.6*0.92 = 1.47 against 1.6*0.8 = 1.28. Seven systems to my five is
	# 1.40 — above the harsh discount, below the mild one. A first version used 1.17x, which is under BOTH,
	# so making the two factors equal changed nothing and the counter-check came back empty.
	var e2 := _state(5, [1, 1, 1, 1, 1, 1, 1, -1, -1], al)
	e2["allied_victory"] = false
	e2["tactic"] = Player.AiTactic.ECONOMY
	e2["new_ai_state"]["attacker_history"] = {1: 2}
	if AiController._evaluate_terminate_alliance(e2, 1):
		_fails.append("ECONOMY left at 1.40x with a record — that clears the HARSH discount (1.28) but not "
			+ "its own milder one (1.47), so the two factors have become one")


## ToDo #142 — EVERY cause has to be graded by persona, not only the fronts.
##
## ⚠ Before this, "no room left to grow" fired identically for all three personas and "below the average
## power" identically for two of them — so two of the three arguments for a pact carried no character at
## all. The same held on the way out: ECONOMY returned to the grievances before the one reason that is
## entirely about GROWTH, which is the very thing that persona exists for.
func _check_every_cause_is_graded_not_just_the_fronts() -> void:
	# ── growth room ─────────────────────────────────────────────────────────────────────────────
	# ONE unclaimed star left, no pressure, ahead on power. ECONOMY reads the writing on the wall;
	# BALANCED waits until the room is actually gone; FORTRESS does not care about land at all.
	var one_left := _state(3, [1, -1], [], 1.4)
	for t in [Player.AiTactic.ECONOMY, Player.AiTactic.BALANCED, Player.AiTactic.FORTRESS]:
		one_left["tactic"] = t
		var wants: bool = AiController._evaluate_alliance_want(one_left, t)
		if t == Player.AiTactic.ECONOMY and not wants:
			_fails.append("ECONOMY ignores the last free star — anticipating the end of growth is its whole "
				+ "reading of the board")
		if t == Player.AiTactic.BALANCED and wants:
			_fails.append("BALANCED already wants a pact with a free star left — that is ECONOMY`s timing")
	# ⚠ Control: with the room actually gone, BALANCED must want one — otherwise the check above passes on
	# a persona that never wants anything.
	var none_left := _state(3, [1, 1], [], 1.4)
	none_left["tactic"] = Player.AiTactic.BALANCED
	if not AiController._evaluate_alliance_want(none_left, Player.AiTactic.BALANCED):
		_fails.append("control failed — BALANCED does not want a pact even with no room left")

	# ── falling behind ──────────────────────────────────────────────────────────────────────────
	# Dominance 0.9 with a single quiet border: BALANCED and ECONOMY react to the slip, FORTRESS is
	# already committed by the border itself.
	var slip := _state(3, [1, -1, -1], [], 0.9)
	for t in [Player.AiTactic.BALANCED, Player.AiTactic.ECONOMY]:
		slip["tactic"] = t
		if not AiController._evaluate_alliance_want(slip, t):
			_fails.append("a slip below average does not move persona %d" % t)
	# ⚠ FORTRESS is not graded on this cause AT ALL, and that is the honest state: with one front it
	# already wants a pact, and with none `border.is_empty()` refuses regardless. A first draft gave it
	# dominance and growth clauses; the test showed they could never decide anything. Asserted here so the
	# next reader does not mistake the missing grading for an oversight.
	slip["tactic"] = Player.AiTactic.FORTRESS
	if not AiController._evaluate_alliance_want(slip, Player.AiTactic.FORTRESS):
		_fails.append("FORTRESS does not want a pact at a border — that is its one and only cause")
	var far_off := _state(3, [], [], 0.3)
	far_off["tactic"] = Player.AiTactic.FORTRESS
	if AiController._evaluate_alliance_want(far_off, Player.AiTactic.FORTRESS):
		_fails.append("FORTRESS wants a pact with nobody bordering it, however far it has fallen behind")
	# ⚠ And "unknown" (-1) must never read as "behind".
	var unknown := _state(3, [1, -1, -1], [], -1.0)
	unknown["tactic"] = Player.AiTactic.BALANCED
	if AiController._evaluate_alliance_want(unknown, Player.AiTactic.BALANCED):
		_fails.append("an UNKNOWN dominance (-1) was read as falling behind")


## ToDo #147 — do not sign what you would leave next turn.
##
## ⚠ Measured over 800 games: 56 % of pacts were terminated within ONE turn of signing, median time to
## termination 1 turn, 76 % gone before they could ever pay a shared win. Not the #45 oscillation — 84 %
## of pairs formed only once — but a diplomacy that undoes itself, because ENTRY never asked what EXIT
## would say. Both sides consult _lead_bar now.
func _check_entry_does_not_sign_what_exit_would_break() -> void:
	# p1 already holds 4 systems to my 2 — 2.0x, past every persona`s leaving bar. p2 holds 2 and borders
	# me just as widely, so it is the partner that survives contact with the exit rule.
	var st := _state(2, [1, 1, 1, 1, 2, 2], [], 1.2)
	st["tactic"] = Player.AiTactic.BALANCED
	var pick: int = AiController._choose_alliance_partner(st, Player.AiTactic.BALANCED)
	if pick == 1:
		_fails.append("proposed to a partner already 2.0x my size — the leaving rule condemns it at once, "
			+ "so the pact would be signed and broken the next turn")
	if pick != 2:
		_fails.append("did not fall back to the viable partner p2 — got p%d" % pick)
	# ...and the same on the receiving side.
	# ⚠ ToDo #177 — REVERSED. Accepting is now correct, and the refusal is what would be wrong. Measured
	# over 1600 games (`docs/sim-runs/entry-veto-177`): among players ever at a 2.5x disadvantage, the one
	# who signs with the giant is eliminated 46 % against 29 % and wins 11 % against 6 %, almost all of it
	# shared — 0.121 expected points against 0.083 under 3/1/0. The entry was refusing a paying move
	# ~1824 times per 1600-game arm.
	if not AiController._offer_refusal_reason(st, Player.AiTactic.BALANCED, 1, {}).is_empty():
		_fails.append("refused an offer from a partner 2.0x my size — #177 removed that veto, and the "
			+ "board it protects against is one the small player profits from")
	if not AiController._offer_refusal_reason(st, Player.AiTactic.BALANCED, 2, {}).is_empty():
		_fails.append("refused a viable partner — the guard is cutting more than the contradiction")
	# ⚠ ToDo #150/#177 — FORTRESS used to screen at its own 1.5 bar here. It no longer screens on SIZE at
	# all: with #177 the entry asks the exit rule literally, and the exit needs the lead to have WIDENED
	# since signing (AL-84), which a pact that does not exist cannot have done. Its loyalty is unaffected —
	# what FORTRESS still refuses are the grievance reasons, checked elsewhere in this file.
	st["tactic"] = Player.AiTactic.FORTRESS
	if not AiController._offer_refusal_reason(st, Player.AiTactic.FORTRESS, 1, {}).is_empty():
		_fails.append("FORTRESS still screens a partner on SIZE at the entry — #177 removed that")
	# ...but at 1.3x it stays where BALANCED (1.25) would already go.
	var mid := _state(3, [1, 1, 1, 1, 2, -1], [], 1.2)
	mid["tactic"] = Player.AiTactic.FORTRESS
	if not AiController._offer_refusal_reason(mid, Player.AiTactic.FORTRESS, 1, {}).is_empty():
		_fails.append("FORTRESS refused a partner at 1.33x — below its 1.5 bar, and refusing there would "
			+ "deny the fortress the strong ally that is its whole strategy")


## ToDo #149 — entry must ask ALL the leaving reasons, not just the size ratio.
##
## ⚠ #147 fixed one of three and the measurement barely moved: 56 % -> 55 % of pacts terminated within a
## turn. The size ratio was not what drove the churn. Reason (3) was — it asked only whether the ally was
## BIGGER, which one system satisfies, so it fired the turn after almost every signature. Entry and exit
## have to ask the same question, and the same THRESHOLD is what makes it the same question.
func _check_entry_checks_EVERY_leaving_reason() -> void:
	# ── would fence me in ──────────────────────────────────────────────────────────────────────
	# p1 is my only border and there is no unclaimed star in reach: signing means I can never grow, which
	# is exactly leaving reason (2).
	var walled := _state(2, [1, 1], [], 1.2)
	walled["tactic"] = Player.AiTactic.BALANCED
	if AiController._choose_alliance_partner(walled, Player.AiTactic.BALANCED) == 1:
		_fails.append("proposed to my only border with no room left — that pact fences me in, which is a "
			+ "leaving reason, so it must not be an entry")
	# ⚠ Control: with a free star in reach the same partner is fine, or the rule would refuse everything.
	var room := _state(2, [1, 1, -1], [], 1.2)
	room["tactic"] = Player.AiTactic.BALANCED
	if AiController._choose_alliance_partner(room, Player.AiTactic.BALANCED) != 1:
		_fails.append("control failed — with room to grow the same partner is refused too")

	# ── allied with someone who attacked me ────────────────────────────────────────────────────
	var withEnemy := _state(2, [1, 1, 2, -1], [], 1.2)
	withEnemy["tactic"] = Player.AiTactic.BALANCED
	withEnemy["alliances"] = [{"id": "x", "player_a": 1, "player_b": 2, "status": "active"}]
	withEnemy["new_ai_state"]["attacker_history"] = {2: 3}
	withEnemy["new_ai_state"]["recent_attackers"] = {2: ShipTypes.ALLY_ATTACK_VETO_TURNS}
	if AiController._choose_alliance_partner(withEnemy, Player.AiTactic.BALANCED) == 1:
		_fails.append("proposed to a player allied with someone who has attacked me — the exit rule "
			+ "leaves over exactly that")

	# ⚠ A "prefer the non-larger candidate" assertion stood here and was removed with the rule it tested:
	# the counter-check could not make it fail, because the hard bar excludes the too-large partner and the
	# tie-break already prefers the weaker of two equals. Kept as a note so the gap is not read as an
	# oversight — see _choose_alliance_partner.

	# ── and leaving reason (3) uses the SAME threshold ─────────────────────────────────────────
	# An ally 1.2x my size with a weaker rival free must NOT be dropped: 1.2 is under the bar, and the old
	# test `theirs > mine` — satisfied by a single star — is what drove 55 % of pacts to end within a turn.
	var al3: Array = [{"id": "a0", "player_a": 0, "player_b": 1, "status": "active", "formed_turn": 2}]
	var mild := _state(5, [1, 1, 1, 1, 1, 1, 2], al3)
	mild["allied_victory"] = false
	mild["tactic"] = Player.AiTactic.BALANCED
	if AiController._evaluate_terminate_alliance(mild, 1):
		_fails.append("left an ally merely 1.2x my size because some rival is smaller — entry and exit "
			+ "must use the same threshold, or every pact ends the turn after it starts")
	# ⚠ Control: past the bar the reason must still fire, or the fix has simply switched it off.
	var wide := _state(4, [1, 1, 1, 1, 1, 1, 2], al3)
	wide["allied_victory"] = false
	wide["tactic"] = Player.AiTactic.BALANCED
	if not AiController._evaluate_terminate_alliance(wide, 1):
		_fails.append("control failed — an ally at 1.5x with a weaker rival free is not left either, so "
			+ "reason (3) has been disabled rather than aligned")


## ToDo #150 — a partner's FLEET is no longer a reason to leave.
##
## ⚠ Instrumented over 60 games, `partner_str > own_str * 1.5` fired 46 of 62 terminations — more than
## every other reason together — and it is what kept 56 % of pacts alive for under a turn through both
## #147 and #149. Those aligned entry and exit on SYSTEMS while the trigger was measured in FLEETS.
## Systems are production and therefore the path to the threshold; a fleet is spent the turn it attacks,
## and it swings every turn, so it cannot carry a decision that costs a notice period to reverse.
## ToDo #152 — AN OLD ENEMY MAY BECOME AN ALLY; A CURRENT ONE MAY NOT.
##
## ⚠ The entry read `attacker_history`, which only ever counts up and is never forgiven, as an absolute
## veto — while the exit reads the very same record as a DISCOUNT on patience. Measured over 120 games,
## the share of candidate checks refused for "this player attacked me once" runs 5.6 % in turns 1-10 and
## 95.2 % in turns 71-80. The door closed monotonically, and since a bloc needs an existing pact plus a
## third applicant, blocs could only ever arise after it had shut (1 of 800 games, ToDo #152).
##
## The split asserted here is the one this file already spelled out in words two functions above: a
## partner who attacked BEFORE the pact lowers the bar, "and a former enemy is exactly who a pact is most
## worth having with".
func _check_recency_vetoes_and_memory_only_discounts() -> void:
	var current := _state(3, [1, -1, -1], [], 1.2)
	current["tactic"] = Player.AiTactic.BALANCED
	current["new_ai_state"]["attacker_history"] = {1: 2}
	current["new_ai_state"]["recent_attackers"] = {1: ShipTypes.ALLY_ATTACK_VETO_TURNS}
	if AiController._offer_refusal_reason(current, Player.AiTactic.BALANCED, 1, {}).is_empty():
		_fails.append("accepted an offer from a player that is attacking me right now")
	if AiController._choose_alliance_partner(current, Player.AiTactic.BALANCED) == 1:
		_fails.append("proposed to a player that is attacking me right now")

	# ⚠ The SAME board with the TTL run out. Only `recent_attackers` differs, so if the two ever collapse
	# back into one signal this assertion fails rather than quietly passing.
	var former := _state(3, [1, -1, -1], [], 1.2)
	former["tactic"] = Player.AiTactic.BALANCED
	former["new_ai_state"]["attacker_history"] = {1: 2}
	former["new_ai_state"]["recent_attackers"] = {}
	if not AiController._offer_refusal_reason(former, Player.AiTactic.BALANCED, 1, {}).is_empty():
		_fails.append("refused an offer from a FORMER enemy whose attack has aged out — the record is a "
			+ "discount on patience, not a life sentence, and a former enemy is who a pact is most worth "
			+ "having with")
	if AiController._choose_alliance_partner(former, Player.AiTactic.BALANCED) != 1:
		_fails.append("would not propose to a former enemy whose attack has aged out")

	# ...and the memory still does its own job: the bar inside the pact is lower for that partner.
	if not is_equal_approx(AiController._lead_bar(Player.AiTactic.BALANCED, true),
			maxf(ShipTypes.ALLY_LEAD_BAR_FLOOR,
				ShipTypes.ALLY_LEAD_BAR_BALANCED * ShipTypes.ALLY_GRUDGE_BALANCED)):
		_fails.append("the attack record no longer discounts patience — recency took over BOTH jobs")


func _check_a_big_FLEET_is_not_a_reason_to_leave() -> void:
	var al: Array = [{"id": "a0", "player_a": 0, "player_b": 1, "status": "active", "formed_turn": 2}]
	# Equal systems (3 each, so no size reason), but the partner's fleet is six times mine.
	# ⚠ ToDo #151 — TWO free stars, not one: ECONOMY's room threshold IS one (`_room_bar`), so a single
	# free star left this board fenced-in for that persona alone and the fleet assertion tested the fence.
	var st := _state(3, [1, 1, 1, -1, -1], al)
	st["allied_victory"] = false
	for k in st["known_systems"]:
		if int(k["owner_id"]) == 1:
			k["fighter_count"] = 60
	for t in [Player.AiTactic.BALANCED, Player.AiTactic.ECONOMY, Player.AiTactic.FORTRESS]:
		st["tactic"] = t
		if AiController._evaluate_terminate_alliance(st, 1):
			_fails.append("persona %d left a partner with equal SYSTEMS but a bigger fleet — fleets swing "
				% t + "every turn and the size rule already covers outgrowing me")
	# ⚠ Control: the same board with the partner actually holding more SYSTEMS must still end it for
	# BALANCED, or the removal has simply switched termination off.
	var bigger := _state(4, [1, 1, 1, 1, 1, 1, -1], al)
	bigger["allied_victory"] = false
	bigger["tactic"] = Player.AiTactic.BALANCED
	if not AiController._evaluate_terminate_alliance(bigger, 1):
		_fails.append("control failed — a partner at 1.5x my SYSTEMS is not left either, so termination "
			+ "has been disabled rather than re-based")


## ⚠ ToDo #158 — the OBJECT branch of `AllianceRules._prod`, which every fixture in this file misses.
##
## `owned_systems` holds real `StarSystem` nodes in every path that matters — SP, MP and the simulator all
## go through `AiController._build_state` — while `known_systems` holds Dictionaries. Every test board here
## and in `alliance_options_test` is Dictionaries on both sides, so the branch that actually runs in a game
## was covered by nothing. If `production_rate` were renamed on the node, `bloc_share` would quietly return
## `{}`, the two prompt lines would fall silent and the hold clause would stop firing — and all 29 checks
## would still pass. That is the shape of defect this whole series keeps finding (AL-79), so it gets an
## assertion rather than an assumption.
func _check_the_share_reads_a_REAL_system_object() -> void:
	var s0 := StarSystem.new()
	s0.system_id = 100
	s0.owner_id = 0
	s0.production_rate = 4
	var s1 := StarSystem.new()
	s1.system_id = 101
	s1.owner_id = 0
	s1.production_rate = 4
	var st := {
		"player_id": 0,
		"victory_condition": "dom60",
		"owned_systems": [s0, s1],
		"known_systems": [
			{"owner_id": 1, "production_rate": 4, "position": Vector2(60, 0)},
			{"owner_id": -1, "production_rate": 8, "position": Vector2(90, 0)},
		],
	}
	# Pair (0,1) holds 8 + 4 = 12 of 20 total production = 60 %; three systems between them.
	var sh: Dictionary = AllianceRules.bloc_share(st, [0, 1])
	if sh.is_empty():
		_fails.append("bloc_share read nothing at all from real StarSystem nodes — production_rate is not "
			+ "being reached on the object branch, and both prompt lines plus the hold clause go silent")
	elif int(sh.get("pct", -1)) != 60:
		_fails.append("the share over real StarSystem nodes is %s%%, expected 60%% — 33%% would mean the "
			% str(sh.get("pct", -1)) + "two OWN systems contributed nothing")
	elif int(sh.get("count", -1)) != 3:
		_fails.append("the pair's system count is %s, expected 3" % str(sh.get("count", -1)))
	elif int(sh.get("need", -1)) != 60:
		_fails.append("dom60 did not come back as 60%% — got %s" % str(sh.get("need", -1)))
	s0.free()
	s1.free()


## ⚠ ToDo #159 / AL-83 — the reason must TRAVEL, not just be computed.
##
## `_compute_diplomacy_actions` knew the token and emitted `{"type": "terminate", "alliance_id": …}`, so
## `games.jsonl` recorded that a pact ended and never a word about why. When #158 exposed that 43 % of
## pacts die within one turn, the log could show the number and nothing about its cause — the same shape
## as the ledger hole AL-78 closed, one field further in.
func _check_the_terminate_action_carries_its_reason() -> void:
	# p1 holds 3 systems to my 2 = 1.5x: reason (1) fires for BALANCED. Long past the hold window, and
	# with no share threshold, so nothing can hold it back.
	var al: Array = [{"id": "a0", "player_a": 0, "player_b": 1, "status": "active", "formed_turn": 2}]
	var st := _state(4, [1, 1, 1, 1, 1, 1, 2], al)
	st["victory_condition"] = "conquest"
	var acts: Array = AiController._compute_diplomacy_actions(st, Player.AiTactic.BALANCED)
	var found := false
	for a in acts:
		if str(a.get("type", "")) != "terminate":
			continue
		found = true
		if str(a.get("reason", "")) != "outgrows_me":
			_fails.append("the terminate action carries reason '%s', expected the token 'outgrows_me' — "
				% str(a.get("reason", "")) + "without it the log records that a pact ended and not why")
	if not found:
		_fails.append("no terminate action on a board where the ally holds 1.5x my systems — the fixture "
			+ "proves nothing about the reason")


## ⚠ ToDo #159 / AL-84 — "bigger than me" is not "OUTGROWING me". Two guards, measured separately.
##
## Shared vision is the alliance's main benefit (AL-48/AL-49) and `outgrows_me` counts the partner's SEEN
## systems, so the pact itself changes the quantity the rule reads: over 1600 games, 97 % of terminations
## were `outgrows_me` and 751 of them landed at a pact age of exactly 1, with the ally fully visible in
## 99 % of those turns and only partly visible when the offer was judged. The ally did not grow — the pact
## revealed it.
func _check_a_lead_must_be_real_and_new() -> void:
	var al: Array = [{"id": "a0", "player_a": 0, "player_b": 1, "status": "active", "formed_turn": 2}]
	var board := func(mine: int, theirs: int, base) -> Dictionary:
		var owners: Array = []
		for i in range(theirs):
			owners.append(1)
		owners.append(-1)
		owners.append(-1)
		var st := _state(mine, owners, al)
		st["allied_victory"] = false
		st["tactic"] = Player.AiTactic.BALANCED
		if base != null:
			st["new_ai_state"]["ally_baseline"] = {1: float(base)}
		return st

	# ── (2) the absolute floor ──────────────────────────────────────────────────────────────────────
	# 3:2 is 1.5x and one single system. Half of all firings measured hung on exactly one system.
	if AiController._terminate_reason(board.call(2, 3, null), 1) != "":
		_fails.append("left an ally holding ONE system more (3:2) — a ratio at denominator 2 is a step "
			+ "function, not a statement about power")
	# ...but a real lead still ends it, or the floor has simply switched the rule off.
	if AiController._terminate_reason(board.call(2, 4, null), 1) != "outgrows_me":
		_fails.append("control failed — 4:2 is two systems clear and 2.0x and was NOT left, so the floor "
			+ "disabled the rule instead of narrowing it")

	# ── (1) growth against the baseline ─────────────────────────────────────────────────────────────
	# Already 1.5x when the pact was signed, still 1.5x: nothing has happened. This is the case the
	# measurement found — the ally became visible, not bigger.
	if AiController._terminate_reason(board.call(4, 6, 1.5), 1) != "":
		_fails.append("left an ally that is exactly as far ahead as it was at signature — that is what "
			+ "the pact REVEALED, not what the ally did")
	# Widened from 1.5x to 1.75x: that IS the thing the rule claims to measure.
	if AiController._terminate_reason(board.call(4, 7, 1.5), 1) != "outgrows_me":
		_fails.append("an ally that widened its lead by a full ALLY_LEAD_GROWTH_STEP was kept — the rule "
			+ "now measures nothing at all")
	# ⚠ Control: a LOW baseline must not suppress. Same board as the first case, other history.
	if AiController._terminate_reason(board.call(4, 6, 1.0), 1) != "outgrows_me":
		_fails.append("control failed — an ally that grew from 1.0x to 1.5x was kept, so the baseline "
			+ "suppresses everything rather than only what did not change")
	# ⚠ ToDo #177 — THE ENTRY NO LONGER JUDGES SIZE, and this assertion is now the other way round.
	# AL-84 had the entry judge absolutely, on the argument that self-protection would otherwise have
	# nowhere to act. That argument was measured and lost: the pact it protected against pays the small
	# player ~46 % more expected points, and refusing it cost shared wins (265 -> 291 when the veto went).
	# The entry now asks the exit rule LITERALLY — no history, no widening, no reason — which also
	# restores AL-76 instead of carving an exception beside it.
	var cand: Dictionary = board.call(4, 6, 1.5)
	if AiController._would_leave_at_once(cand, 1, Player.AiTactic.BALANCED) != "":
		_fails.append("the entry still refuses on size — #177 removed that, and `_lead_is_real` is the "
			+ "only place it could come back from")
	# ⚠ ...and the switch has to bring it back, or the measured arm cannot be reproduced.
	OS.set_environment("WRS_ABLATE", "entry_size_veto")
	var back: String = AiController._would_leave_at_once(board.call(4, 6, 1.5), 1, Player.AiTactic.BALANCED)
	OS.set_environment("WRS_ABLATE", "")
	if back != "outgrows_me":
		_fails.append("WRS_ABLATE=entry_size_veto did not restore the old entry refusal — got '%s'" % back)

	# ── both switches, so the three measured arms are real and not one arm three times ──────────────
	for sw in ["lead_floor", "lead_baseline"]:
		OS.set_environment("WRS_ABLATE", sw)
		var off: String = AiController._terminate_reason(
			board.call(2, 3, null) if sw == "lead_floor" else board.call(4, 6, 1.5), 1)
		OS.set_environment("WRS_ABLATE", "")
		if off != "outgrows_me":
			_fails.append("WRS_ABLATE=%s did not restore the pre-#159 behaviour (got '%s') — the arm that "
				% [sw, off] + "is supposed to isolate this guard would measure the same thing twice")


## ⚠ ToDo #159 — and the baseline must be WRITTEN by the real state builder, not only read.
##
## `_lead_is_real` falls back to the absolute comparison when no baseline is recorded, which is right for
## a save from before this change and wrong as a permanent state: if the builder ever stopped writing it,
## the whole guard would vanish and every board in the test above would still pass, because those set the
## baseline by hand. So this one drives `AiController._build_state`.
func _check_the_builder_writes_the_baseline() -> void:
	var sys: Array = []
	for i in range(2):
		var s0 := StarSystem.new()
		s0.system_id = i
		s0.owner_id = 0
		s0.position = Vector2(i * 10, 0)
		s0.production_rate = 3
		sys.append(s0)
	for i in range(3):
		var s1 := StarSystem.new()
		s1.system_id = 10 + i
		s1.owner_id = 1
		s1.position = Vector2(60 + i * 10, 0)
		s1.production_rate = 3
		sys.append(s1)
	var memory := {0: {}}
	for i in range(3):
		memory[0][10 + i] = {"owner_id": 1, "fighter_count": 5, "bomber_count": 0, "seen_turn": 4}
	var al: Array = [{"id": "a0", "player_a": 0, "player_b": 1, "status": "active", "formed_turn": 4}]
	var st: Dictionary = AiController._build_state(0, Player.AiTactic.BALANCED, sys, [], memory,
		[], [], [], {}, [], 5, al, [], [])
	var base: Dictionary = st["new_ai_state"].get("ally_baseline", {})
	if not base.has(1):
		_fails.append("the state builder recorded NO baseline for an active pact — _lead_is_real then "
			+ "falls back to the absolute comparison and the whole guard is silently gone")
	elif absf(float(base[1]) - 1.5) > 0.001:
		_fails.append("the baseline for a partner holding 3 systems against my 2 is %s, expected 1.5"
			% str(base.get(1)))
	# ⚠ ...and it must NOT survive the pact. A dissolved pact whose baseline lingers would let a re-formed
	# one inherit a stale figure and never fire again.
	var gone: Array = [{"id": "a0", "player_a": 0, "player_b": 1, "status": "dissolved", "formed_turn": 4}]
	var st2: Dictionary = AiController._build_state(0, Player.AiTactic.BALANCED, sys, [], memory,
		[], [], [], {"ally_baseline": {1: 1.5}}, [], 6, gone, [], [])
	if (st2["new_ai_state"].get("ally_baseline", {}) as Dictionary).has(1):
		_fails.append("the baseline outlived the pact — a re-formed alliance would inherit it and the "
			+ "rule could never fire again")
	for s in sys:
		s.free()


## ⚠ ToDo #172 — der Ablehnungsgrund muss an der AKTION hängen, nicht nur berechnet werden.
##
## `nledger` prüft den Weg ins Log, fährt dafür aber `_hotseat_alliance_cancel` direkt. Ohne diese
## Zusicherung bliebe die Strecke KI → Aktion ungeprüft — genau die Lücke, die bei der Kündigung erst
## #159 geschlossen hat, nachdem der Token dort jahrelang berechnet und weggeworfen wurde.
func _check_the_cancel_action_carries_its_reason() -> void:
	# ⚠ Die erste Fassung dieser Zusicherung hat den Defekt aus #172 mitgeschrieben: sie liess p1 zahlen —
	# fuer UNS also eine EINGEHENDE Zahlung — und erwartete eine Ablehnung. Ein Geschenk abzulehnen war nie
	# begruendbar; es fiel nur nie auf, weil im reinen Heuristik-Betrieb niemand Terme stellt.
	var mk := func(pay_a: int, pay_b: int) -> Dictionary:
		var st := _state(2, [1, -1, -1])          # 2 eigene Systeme a 10 Jaeger = 20
		st["negotiations"] = [{
			"negotiation_id": "n", "player_a": 1, "player_b": 0, "last_modified_by": 1,
			"approved_by": [1], "group_id": "", "expires_turn": 99,
			"terms": {"notice_rounds": 3, "pay_a_fighters": pay_a, "pay_a_bombers": 0,
				"pay_b_fighters": pay_b, "pay_b_bombers": 0}}]
		return st
	var kind := func(st: Dictionary) -> String:
		for a in AiController._compute_diplomacy_actions(st, Player.AiTactic.BALANCED):
			if str(a.get("type", "")) == "cancel":
				return "cancel:" + str(a.get("reason", ""))
			if str(a.get("type", "")) == "approve":
				return "approve"
		return "nichts"

	# (a) EINGEHEND: p1 zahlt uns 5 Jaeger. Ein Geschenk — muss angenommen werden.
	if kind.call(mk.call(5, 0)) != "approve":
		_fails.append("ein Angebot, bei dem der ANDERE zahlt, wurde abgelehnt — das war AI-70s zweiter "
			+ "Fehler: es prueft beide Richtungen, obwohl nur die eigene etwas kostet")
	# (b) AUSGEHEND und teuer: wir zahlen 8 von 20 = 40 %, ueber ALLY_MAX_PAYMENT_SHARE.
	var pricey: String = kind.call(mk.call(0, 8))
	if pricey != "cancel:price_too_high":
		_fails.append("eine Zahlung von 40 %% der eigenen Streitmacht wurde nicht als zu teuer abgelehnt "
			+ "— got '%s'" % pricey)
	# (c) AUSGEHEND und billig: 2 von 20 = 10 %, unter der Schwelle.
	if kind.call(mk.call(0, 2)) != "approve":
		_fails.append("eine Zahlung von 10 %% der eigenen Streitmacht wurde abgelehnt — die Bewertung ist "
			+ "wieder ein pauschales Nein")
	# ⚠ KONTROLLE: ohne jede Zahlung wird angenommen, sonst zeigt (b) auf etwas anderes.
	if kind.call(mk.call(0, 0)) != "approve":
		_fails.append("Kontrolle fehlgeschlagen — auch ohne Zahlung wird abgelehnt, die Zusicherungen "
			+ "oben zeigen also nicht auf die Preisbewertung")
