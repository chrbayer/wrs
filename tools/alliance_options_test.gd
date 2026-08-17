extends SceneTree

# #45 / FUT-49 §8 Stufe 3a: what the engine will REJECT and what the model is OFFERED have to be the same
# set. When they were not, the model proposed into a void every turn — 97% of 534 measured proposals died
# on a silent `return` and nothing ever came back.
#
# The rule itself has since changed: an allied player may now take a further partner (that is what joining
# a bloc IS), so the old assertions here are inverted deliberately. What still blocks is narrower — being
# in the same bloc already, or serving a notice period. Both directions are asserted, because a filter
# that blocks nothing would pass "the join is offered" just as vacuously as one that blocks everything
# passed the old checks.
#
# The test drives the REAL producer (LlmPromptBuilder.diplomacy_id_sets, which feeds prompt + GBNF +
# parser alike) rather than a hand-written fixture, so it cannot confirm my own assumption about the
# data shape. Run: godot --headless --script res://tools/alliance_options_test.gd

var _fails: Array[String] = []


func _init() -> void:
	_check_free_field_offers_everyone()
	_check_allied_proposer_may_still_join()
	_check_same_bloc_is_not_offered()
	_check_cap_is_not_the_same_bloc_rule()
	_check_notice_period_still_blocks()
	_check_member_gets_its_own_negotiation()
	_check_join_tag_is_quantified()
	_check_join_tag_states_what_it_BUYS()
	_check_parser_refuses_a_barred_partner()
	_check_rules_explain_what_a_pact_buys()
	_check_grammar_rule_names_are_legal()
	_check_every_decision_carries_its_own_reason()
	_check_seek_ally_is_binding()
	_check_affirm_is_offered_beside_terminate()
	_check_the_pact_is_always_on_the_table()
	_check_break_pressure_reports_a_change_not_a_state()
	_check_holding_states_its_return_on_both_sides()
	_check_being_fenced_in_is_pressure_too()
	_check_the_endgame_line_matches_the_ruleset()
	_check_the_field_narrowing_is_an_event()
	_check_every_ablation_switch_actually_bites()
	_check_real_events_still_show_as_pressure()
	_check_entry_pressure_reports_a_change_not_a_state()
	_check_entry_pressure_is_silent_when_it_points_nowhere()
	_check_ablation_hides_the_line_but_not_the_measurement()
	_check_join_return_ablation_leaves_the_rest_intact()
	_check_notice_says_what_it_forbids()
	if _fails.is_empty():
		print("[alli] RESULT PASS — options match the join rule; each member gets its own negotiation")
		quit(0)
		return  # quit() only REQUESTS a quit at end of frame — without this the FAIL block runs too
	for f in _fails:
		print("[alli] FAIL — %s" % f)
	print("[alli] RESULT FAIL")
	quit(1)


## ToDo #117 — the pact is on the table EVERY turn; what holds it is the presumption, not a hidden option.
##
## ⚠ This deliberately reverses half of #95. That fix did two things at once — it named `affirm` as a move
## AND it hid the options on quiet turns — and only the pair was ever measured. The hiding put betrayal in
## the wrong place: its sharpest trigger was "only two of you left", far too late for the case that
## matters, where a weaker partner watches its ally run away with the game while a beatable rival is still
## on the board. A binary gate also cannot express SPEED, and how fast a player reaches for betrayal is
## exactly what a persona should decide.
##
## So the option stays, and three things carry the load instead: `affirm` remains a real move, the line
## states that the pact STANDS unless you act, and the pressure is quantified.
func _check_the_pact_is_always_on_the_table() -> void:
	var st := _state([{"player_a": 0, "player_b": 1, "status": "active", "id": "al_0"}])
	var ids: Array = LlmPromptBuilder.diplomacy_id_sets(st)["alliance_ids"]
	if ids != ["al_0"]:
		_fails.append("an active pact is not offered for a decision — got %s" % str(ids))
	var opts := LlmPromptBuilder.diplomacy_options(st)
	if not "STANDS unless you act" in opts:
		_fails.append("the option does not state the presumption to KEEP — got: %s" % opts.substr(0, 200))
	if not ("affirm" in opts and "terminate" in opts):
		_fails.append("both moves must stay named (the half of #95 that holds) — got: %s" % opts.substr(0, 200))
	# On a quiet board there is nothing to argue, so the pressure line is absent — but the option is not.
	if "PRESSURE TO BREAK" in opts:
		_fails.append("pressure was invented on a quiet board — got: %s" % opts.substr(0, 240))
	# And the parser must accept both, or the option would be decoration.
	var ctl = load("res://scripts/llm_ai_controller.gd").new()
	var body := '{"posture":"defend","primary_target_owner":-1,"production_stance":"fighters",' \
		+ '"reason":"x","notes":[],"seek_ally":false,"diplomacy":[{"type":"%s","id":"al_0"}],"speak":false}'
	for mv in ["affirm", "terminate"]:
		if ctl._parse_diplomacy(body % mv, st).size() != 1:
			_fails.append("the parser dropped %s although the pact is on the table" % mv)
	ctl.free()


## ToDo #123 — the exit-side pressure reports a CHANGE, exactly like the entry side since #120.
##
## ⚠ This test exists because the version it replaces was WRONG, and I argued for keeping it. #122 reasoned
## that this side may stay state-based because its text moves from turn to turn (1.25x → 3.0x) — measured
## in docs/sim-runs/arms3-event-pressure and falsified: pressure stood on 80 % of pact-turns and the
## termination rate was 4 % either way (p = 0.746), the same inertness the entry side had at 6 % vs 5 %.
## A moving number is not a moment. So the assertions below are the PAIR shape #120 uses — same board,
## once changed and once merely persisting — which is the check the old version could not have passed.
## ToDo #157 — WHAT HOLDING IS WORTH, on both sides of the decision.
##
## ⚠ The prompt argued one way. On a pact you hold, the stakes named the COST of sharing ("a solo win
## scores 2 more") next to a block headed PRESSURE TO BREAK; on a candidate, a plain pair got no return
## statement at all, because bloc_join_tag returned "" for it as "nothing extra to weigh". Meanwhile the
## heuristic has had an explicit reason to STAY since #132 — `_terminate_reason` returns "" while a shared
## win is close and the clock still runs. The LLM had no counterpart to it anywhere.
func _check_holding_states_its_return_on_both_sides() -> void:
	var board := func(formed: int) -> Dictionary:
		var st := _state([{"player_a": 0, "player_b": 1, "status": "active", "id": "al_0",
			"formed_turn": formed, "notice_rounds": 3}])
		st["current_turn"] = 10
		st["allied_victory"] = true
		# ⚠ Without a share-based victory condition `_victory_share()` is 0 and BOTH new lines are
		# correctly silent — a conquest game has no percentage to work towards. The first version of this
		# fixture omitted it and the assertions failed against working code.
		st["victory_condition"] = "dom60"
		# ⚠ ToDo #158 — production, and FIVE NEUTRALS. Without production nothing can be weighted and
		# `bloc_share` correctly returns nothing at all; without the neutrals this pair would read 80 %,
		# which is the neutral-blind answer the fix removes. 12 of 30 = 40 %.
		st["owned_systems"] = [
			{"position": Vector2(0, 0), "production_rate": 3},
			{"position": Vector2(10, 0), "production_rate": 3},
		]
		st["known_systems"] = [
			{"owner_id": 1, "position": Vector2(60, 0), "production_rate": 3},
			{"owner_id": 1, "position": Vector2(70, 0), "production_rate": 3},
			{"owner_id": 2, "position": Vector2(300, 0), "production_rate": 3},
			{"owner_id": -1, "position": Vector2(100, 0), "production_rate": 3},
			{"owner_id": -1, "position": Vector2(110, 0), "production_rate": 3},
			{"owner_id": -1, "position": Vector2(120, 0), "production_rate": 3},
			{"owner_id": -1, "position": Vector2(130, 0), "production_rate": 3},
			{"owner_id": -1, "position": Vector2(140, 0), "production_rate": 3},
		]
		return st

	# a) the clock is RUNNING (formed 2 turns ago): the stakes must say what the pact is worth and how far
	# it has come, or every argument on the option still points at leaving.
	var running: Dictionary = board.call(8)
	var st_run: String = LlmPromptBuilder.alliance_stakes(running, running["alliances"][0], 1)
	if not "shared win needs" in st_run:
		_fails.append("the pact you hold does not say what a shared win requires — got '%s'" % st_run)
	if not "of the %d turns it must" % ShipTypes.SHARED_WIN_MIN_HOLD_TURNS in st_run:
		_fails.append("the hold clock is not stated while it runs — got '%s'" % st_run)
	# ...and the cost half must survive, or the change merely swapped one one-sided framing for another.
	if not "scores" in st_run:
		_fails.append("the cost of sharing disappeared with the return — got '%s'" % st_run)

	# b) ⚠ CONTROL: once the clock has RUN OUT the line must go. It is a countdown, not wallpaper — the
	# distinction #120 was built on, and without this half the assertion above would be satisfied by a
	# sentence that stands there for the rest of the game.
	var expired: Dictionary = board.call(10 - ShipTypes.SHARED_WIN_MIN_HOLD_TURNS - 3)
	var st_old: String = LlmPromptBuilder.alliance_stakes(expired, expired["alliances"][0], 1)
	if "of the %d turns it must" % ShipTypes.SHARED_WIN_MIN_HOLD_TURNS in st_old:
		_fails.append("the hold clock is still quoted after it has run out — got '%s'" % st_old)

	# c) ⚠ CONTROL: with shared victory OFF there is no shared win to earn and the line must not appear.
	var no_share: Dictionary = board.call(8)
	no_share["allied_victory"] = false
	if "shared win needs" in LlmPromptBuilder.alliance_stakes(no_share, no_share["alliances"][0], 1):
		_fails.append("a shared win is quoted although the mode does not allow one")

	# d) the ENTRY half: a plain pair states what it would buy, as an admission into a bloc has since #128.
	var pair_board: Dictionary = board.call(8)
	var fresh := {"player_id": 0, "current_turn": 10, "allied_victory": true, "alliances": [],
		"victory_condition": "dom60",
		"players_info": [{"id": 0, "is_eliminated": false}, {"id": 1, "is_eliminated": false},
			{"id": 2, "is_eliminated": false}],
		"owned_systems": pair_board["owned_systems"],
		"known_systems": pair_board["known_systems"]}
	var pair_tag: String = LlmPromptBuilder.bloc_join_tag(fresh, 0, 1)
	if not "PAIRING" in pair_tag:
		_fails.append("a plain pair still says nothing about what the pact would buy — got '%s'; that "
			% pair_tag + "was `nothing extra to weigh`, and it is the commonest move in the game")
	if not "shared win needs" in pair_tag:
		_fails.append("the pairing tag does not state the threshold it works towards — got '%s'" % pair_tag)
	# ⚠ ONE arithmetic: the ENTRY tag and the HOLD line below run over the same board, so they must not
	# print different percentages. The bloc branch counted own systems by an `owner_id` that
	# `owned_systems` need not carry, and quoted a lower share than this one (#157).
	if not "40%" in pair_tag:
		_fails.append("the pairing share is not 12 of 30 production = 40%% — got '%s'; own systems are "
			% pair_tag + "probably being dropped from the count")
	# ⚠ ToDo #158 regression guard: 80 % is what this board reads when the five neutrals are dropped from
	# the denominator. It would tell the model this pair is past a 60 % line it is nowhere near.
	if "80%" in pair_tag:
		_fails.append("the neutral-blind share (80%%) is back in the pairing tag — got '%s'" % pair_tag)
	# ...and the SAME number must come out of the hold line, or entry and holding quote two figures.
	if not "40%" in st_run:
		_fails.append("the hold line quotes a different share than the entry tag for the same board — "
			+ "'%s' against '%s'" % [st_run, pair_tag])

	# e2) ⚠ CONTROL: a CONQUEST game has no percentage to work towards, so both lines must stay silent
	# even with shared victory on. This is not hypothetical — it is how the fixtures above first failed.
	var conq := fresh.duplicate(true)
	conq["victory_condition"] = "conquest"
	if not LlmPromptBuilder.bloc_join_tag(conq, 0, 1).is_empty():
		_fails.append("a share threshold is quoted in a conquest game — there is none")
	var conq_al: Dictionary = board.call(8)
	conq_al["victory_condition"] = "conquest"
	if "shared win needs" in LlmPromptBuilder.alliance_stakes(conq_al, conq_al["alliances"][0], 1):
		_fails.append("the held pact quotes a share threshold in a conquest game")

	# e) ⚠ CONTROL: with shared victory off, the pairing tag stays silent too.
	var fresh_off := fresh.duplicate(true)
	fresh_off["allied_victory"] = false
	if not LlmPromptBuilder.bloc_join_tag(fresh_off, 0, 1).is_empty():
		_fails.append("the pairing tag speaks of a shared win in a mode that has none")


func _check_break_pressure_reports_a_change_not_a_state() -> void:
	var board := func(prev: Dictionary) -> Dictionary:
		var st := _state([{"player_a": 0, "player_b": 1, "status": "active", "id": "al_0",
			"formed_turn": 1}])
		st["current_turn"] = 20
		st["owned_systems"] = [{"position": Vector2(0, 0)}, {"position": Vector2(10, 0)}]
		var known: Array = []
		for i in range(6):
			known.append({"owner_id": 1, "position": Vector2(100 + i, 0)})
		for i in range(2):
			known.append({"owner_id": 2, "position": Vector2(300 + i, 0)})
		st["known_systems"] = known
		st["prev_ally"] = prev
		return st

	# a) the ally pulled ahead THIS turn (was level, now 3.0x) — news, and the alternative comes with it.
	var opened: Dictionary = board.call({"1": {"ratio": 1.0, "alt": -1}})
	var pr := LlmPromptBuilder.alliance_break_pressure(opened, 1)
	if not "3.0x your systems" in pr:
		_fails.append("the size gap is not quantified on the turn it opens — got '%s'" % pr)
	if not "this turn" in pr:
		_fails.append("the reason does not mark itself as new — got '%s'" % pr)
	if not "p2 is weaker" in pr:
		_fails.append("the weaker rival is not named as the alternative — this is the move the old gate "
			+ "could never suggest — got '%s'" % pr)
	# The age is context now, not a reason of its own: it may ride along, never appear alone.
	if not "held 19 turns" in pr:
		_fails.append("the pact's age is missing where something DID happen — got '%s'" % pr)

	# b) ⚠ the same 3.0x board one turn later, nothing changed — silence. This is the half that convicts
	# the state-based version, and the half #122 claimed was unnecessary.
	var held: Dictionary = board.call({"1": {"ratio": 3.0, "alt": 2}})
	var still := LlmPromptBuilder.alliance_break_pressure(held, 1)
	if not still.is_empty():
		_fails.append("a gap that merely PERSISTS was reported as pressure — got '%s'; " % still
			+ "measured inert at 4 % vs 4 %, p=0.746 (arms3-event-pressure)")
	# ...and the age must not carry the block on its own, or the wallpaper is back under another name.
	if "held" in still:
		_fails.append("the pact's age appeared as a reason by itself — got '%s'" % still)

	# c) ⚠ ToDo #148 — no history at all IS the turn the pact is signed, and this assertion used to demand
	# SILENCE there. That was the flip side of #120/#123: making the pressure event-shaped killed the
	# wallpaper, and with it every condition that was already true when the pact was signed. A partner
	# 3.0x your size at signature crosses no threshold later and widens no gap, so the model was never
	# told — the reason existed in the rules and never once reached the prompt.
	#
	# The pact itself is the event. Said ONCE, on the turn it is signed.
	var at_signing := LlmPromptBuilder.alliance_break_pressure(board.call({}), 1)
	if not "already larger than you" in at_signing:
		_fails.append("a partner that was ALREADY 3.0x at signature says nothing — got '%s'; that "
			% at_signing + "condition can never become news later, so it is now or never")
	if not "3.0x your systems" in at_signing:
		_fails.append("the size gap is not quantified at signature — got '%s'" % at_signing)
	if not "was already weaker" in at_signing:
		_fails.append("the standing alternative is not named at signature — got '%s'" % at_signing)
	# ⚠ ...and it must NOT repeat: case (b) above is the SAME board with history and stays silent. The two
	# together say "once, then never", which is what separates this from the wallpaper #123 removed.

	# ⚠ Control: an ally NO bigger than you, with history, no rival — nothing to argue either way.
	var calm := _state([{"player_a": 0, "player_b": 1, "status": "active", "id": "al_0",
		"formed_turn": 9}])
	calm["owned_systems"] = [{"position": Vector2(0, 0)}, {"position": Vector2(10, 0)}]
	calm["known_systems"] = [{"owner_id": 1, "position": Vector2(100, 0)}]
	calm["prev_ally"] = {"1": {"ratio": 0.5, "alt": -1}}
	if not LlmPromptBuilder.alliance_break_pressure(calm, 1).is_empty():
		_fails.append("pressure was reported where there is none — got '%s'"
			% LlmPromptBuilder.alliance_break_pressure(calm, 1))


## The genuine EVENTS still have to show up in the pressure — they were never the defect, the hiding was.
func _check_real_events_still_show_as_pressure() -> void:
	var cases := {
		"ally attacked us": func(st: Dictionary) -> void:
			st["relations"] = [{"a": 1, "t": 0, "attacks": 2, "systems_taken": 1,
				"betrayals": [], "gifts": 0, "last_turn": int(st["current_turn"])}],
		"ally broke a pact before": func(st: Dictionary) -> void:
			st["relations"] = [{"a": 1, "t": 0, "attacks": 0, "systems_taken": 0,
				"betrayals": [4], "gifts": 0, "last_turn": 4}],
		"endgame (only two left)": func(st: Dictionary) -> void:
			st["players_info"] = [{"id": 0, "is_eliminated": false}, {"id": 1, "is_eliminated": false},
				{"id": 2, "is_eliminated": true}, {"id": 3, "is_eliminated": true}],
	}
	for label in cases:
		var st := _state([{"player_a": 0, "player_b": 1, "status": "active", "id": "al_0"}])
		(cases[label] as Callable).call(st)
		if LlmPromptBuilder.alliance_break_pressure(st, 1).is_empty():
			_fails.append("no pressure reported for: %s" % label)


func _state(alliances: Array) -> Dictionary:
	# Turn 9 and a scouted rival clear the opening gate (alliance_proposals_allowed).
	var infos: Array = []
	for i in range(4):
		infos.append({"id": i, "is_eliminated": false})
	return {
		# ToDo #135: shared victory ON is the FULL-ruleset default, and it has to be stated — with it off the
		# total-bloc formation bar applies and half these fixtures would be testing that instead.
		"player_id": 0, "current_turn": 9, "ruleset": Ruleset.new(), "allied_victory": true,
		"negotiations": [], "alliances": alliances, "players_info": infos,
		"known_systems": [{"owner_id": 1}], "new_ai_state": {},
	}


func _partners(alliances: Array) -> Array:
	return LlmPromptBuilder.diplomacy_id_sets(_state(alliances))["partner_ids"]


func _expect(got: Array, want: Array, what: String) -> void:
	var g := got.duplicate(); g.sort()
	var w := want.duplicate(); w.sort()
	if g != w:
		_fails.append("%s — expected %s, got %s" % [what, str(w), str(g)])


func _check_free_field_offers_everyone() -> void:
	# Control: with nobody allied, every living rival is a legal partner. Without this the other three
	# checks could pass simply because the filter kills everything.
	_expect(_partners([]), [1, 2, 3], "no alliances anywhere")


## Stufe 3a inverts the old #45 assertion: being allied no longer bars you from proposing. p0 allied to p1
## may still approach p2 and p3 — that is how a bloc grows.
func _check_allied_proposer_may_still_join() -> void:
	_expect(_partners([{"player_a": 0, "player_b": 1, "status": "active", "id": "al_0"}]), [2, 3],
		"an allied proposer may still take a further partner")
	# And an already-allied CANDIDATE is offered too — approaching them means joining their bloc.
	_expect(_partners([{"player_a": 2, "player_b": 3, "status": "active", "id": "al_0"}]), [1, 2, 3],
		"an allied candidate is a join target, not a dead end")


## The control that keeps the check above from passing vacuously: someone already in your bloc is NOT
## offered, including reached through a chain (A-B, B-C puts C in A's bloc).
func _check_same_bloc_is_not_offered() -> void:
	_expect(_partners([{"player_a": 0, "player_b": 1, "status": "active", "id": "al_0"}]), [2, 3],
		"the direct partner is not offered again")
	# ⚠ ToDo #132 — this used to expect NOBODY: with four players a bloc of three leaves one outsider, and
	# admitting him would make the bloc total, which AL-01b forbade. The cap is gone (the price sits on the
	# WIN now — hold plus confirmation round), so the outsider IS offered and only the two members inside
	# the bloc are filtered out. That is the whole point of #132: the move becomes available and expensive
	# instead of unavailable.
	_expect(_partners([
		{"player_a": 0, "player_b": 1, "status": "active", "id": "al_0"},
		{"player_a": 1, "player_b": 2, "status": "active", "id": "al_1"},
	]), [3], "the outsider is offered although admitting him makes the bloc total")


## AL-01b separated from the same-bloc rule: with FIVE players a bloc of three still has room, so the
## outsiders are offered. Without this the check above could pass because the chain rule swallowed
## everything, and the cap would be untested here.
func _check_cap_is_not_the_same_bloc_rule() -> void:
	var st := _state([
		{"player_a": 0, "player_b": 1, "status": "active", "id": "al_0"},
		{"player_a": 1, "player_b": 2, "status": "active", "id": "al_1"},
	])
	st["players_info"] = []
	st["known_systems"] = [{"owner_id": 1}]
	for i in range(5):
		st["players_info"].append({"id": i, "is_eliminated": false})
	var got: Array = LlmPromptBuilder.diplomacy_id_sets(st)["partner_ids"]
	got.sort()
	if got != [3, 4]:
		_fails.append("with five players a bloc of three should still be offered p3 and p4 — got %s" % str(got))


## Stufe 3′a: an admission gives EVERY member its own bilateral negotiation with the newcomer, so a
## member is a party rather than a bystander — and the option must say that agreeing does not close
## anything on its own, or the model reads its "yes" as done and re-proposes when nothing happens.
func _check_member_gets_its_own_negotiation() -> void:
	# p0 allied to p1; p2 applies. That is a group of two: (0,2) and (1,2).
	var st := _state([{"player_a": 0, "player_b": 1, "status": "active", "id": "al_0"}])
	st["negotiations"] = [
		{"negotiation_id": "neg_0", "group_id": "grp_0", "player_a": 1, "player_b": 2,
			"terms": {}, "approved_by": [1, 2], "last_modified_by": 1},
		{"negotiation_id": "neg_1", "group_id": "grp_0", "player_a": 0, "player_b": 2,
			"terms": {}, "approved_by": [2], "last_modified_by": 2},
	]
	var offers: Array = LlmPromptBuilder.diplomacy_id_sets(st)["offer_ids"]
	if offers != ["neg_1"]:
		_fails.append("p0 was not offered ITS OWN negotiation of the admission — got %s" % str(offers))
	var opts := LlmPromptBuilder.diplomacy_options(st)
	if not "part of an admission" in opts:
		_fails.append("the option does not say the pact is part of a group — got: %s" % opts.substr(0, 220))
	# Control: an outsider is party to nothing and must be offered nothing.
	var st2 := _state([])
	st2["negotiations"] = [{"negotiation_id": "neg_0", "group_id": "grp_0", "player_a": 1,
		"player_b": 2, "terms": {}, "approved_by": [1], "last_modified_by": 1}]
	if not LlmPromptBuilder.diplomacy_id_sets(st2)["offer_ids"].is_empty():
		_fails.append("an outsider was offered a negotiation it is not party to")


## LM-95's lesson applied to the join: a bare label was cited 0 times in 141 decisions, a number 5.1% of
## the time. So the tag must carry COUNTS, and it must be absent for a plain two-player pact.
func _check_join_tag_is_quantified() -> void:
	var st := _state([{"player_a": 2, "player_b": 3, "status": "active", "id": "al_0"}])
	var tag := LlmPromptBuilder.bloc_join_tag(st, 0, 2)
	if not "JOINING" in tag:
		_fails.append("no join tag when the candidate has partners — got %s" % tag)
	var digits := 0
	for c in tag:
		if c >= "0" and c <= "9":
			digits += 1
	if digits < 3:
		_fails.append("the join tag carries no magnitudes, only words — got %s" % tag)
	if not "3 must consent" in tag:
		_fails.append("the join tag does not say how many must consent — got %s" % tag)
	# Control: a pact between two unallied players is not a join and gets no tag.
	if LlmPromptBuilder.bloc_join_tag(_state([]), 0, 1) != "":
		_fails.append("a plain two-player pact was labelled a bloc join")


## #95: while `terminate` was the only legal move an allied player had, the model broke EVERY alliance
## (median lifetime 8 turns -> 1). `affirm` has to reach all three consumers that must not drift apart —
## the options text, the grammar and the parser — or the choice is not really on offer.
func _check_affirm_is_offered_beside_terminate() -> void:
	var st := _state([{"player_a": 0, "player_b": 1, "status": "active", "id": "al_0"}])
	# #117: no gate any more — the pact is on the table every turn, so nothing has to be arranged here.
	var opts := LlmPromptBuilder.diplomacy_options(st)
	if not ("affirm" in opts and "terminate" in opts):
		_fails.append("options text names both moves — got: %s" % opts.strip_edges().substr(0, 160))
	var g := LlmPromptBuilder.stage1_grammar(Ruleset.new(), st)
	if not "daff" in g:
		_fails.append("grammar has no affirm rule — the model cannot express it")
	if not "dterm" in g:
		_fails.append("grammar lost the terminate rule")
	# The parser must accept it and map it to the alliance id.
	var ctl = load("res://scripts/llm_ai_controller.gd").new()
	var doctrine := '{"posture":"defend","primary_target_owner":-1,"production_stance":"fighters",' \
		+ '"reason":"x","notes":[],"diplomacy":[{"type":"affirm","id":"al_0"}],"speak":false}'
	var acts: Array = ctl._parse_diplomacy(doctrine, st)
	if acts.size() != 1 or str(acts[0].get("type", "")) != "affirm" or str(acts[0].get("alliance_id", "")) != "al_0":
		_fails.append("parser dropped or mangled affirm — got %s" % str(acts))
	# And a made-up alliance id must still be rejected, exactly like terminate.
	var bogus := doctrine.replace('"al_0"', '"al_99"')
	if not ctl._parse_diplomacy(bogus, st).is_empty():
		_fails.append("parser accepted affirm on an alliance the player is not in")
	ctl.free()


func _check_notice_period_still_blocks() -> void:
	# The engine blocks on `status != "dissolved"`, so an alliance under notice blocks too — while a
	# dissolved one frees both sides again. Mirroring "active" instead would re-open a smaller gap.
	_expect(_partners([{"player_a": 0, "player_b": 1, "status": "terminating", "id": "al_0"}]), [],
		"own alliance under notice")
	_expect(_partners([{"player_a": 0, "player_b": 1, "status": "dissolved", "id": "al_0"}]), [1, 2, 3],
		"dissolved alliance frees both sides")


## ToDo #109 — the PARSER has to agree with the options, or every rule that lives in the list leaks.
## `negotiate` used to be checked against nothing but the opening gate: a free-typed player id went
## straight through, so the cooldown, may_negotiate and the queue were all advisory. Measured in a real
## game: terminated at T7, proposed to the same partner at T12, inside its own cooldown.
func _check_parser_refuses_a_barred_partner() -> void:
	var ctl = load("res://scripts/llm_ai_controller.gd").new()
	var st := _state([])
	var doctrine := '{"posture":"expand","primary_target_owner":-1,"production_stance":"fighters",' \
		+ '"reason":"x","notes":[],"diplomacy":[{"type":"negotiate","id":"1"}],"speak":false}'
	# Control: with p1 a legal partner the action must survive, or the check below proves nothing.
	var ok: Array = ctl._parse_diplomacy(doctrine, st)
	if ok.size() != 1 or int(ok[0].get("partner_id", -1)) != 1:
		_fails.append("a legal negotiate was dropped — got %s" % str(ok))
	# Now bar p1 by a running cooldown; the parser must refuse it, not just the prompt.
	st["new_ai_state"] = {"alliance_cooldowns": {1: 99}}
	if not ctl._parse_diplomacy(doctrine, st).is_empty():
		_fails.append("the parser accepted a proposal to a partner under cooldown — "
			+ "every rule that lives in the options list leaks this way")
	ctl.free()


## ToDo #110 — the rules must explain what an alliance BUYS, not only what it forbids.
##
## ⚠ Measured cause of #108's failure: the digest carried one explanatory sentence about alliances
## ("you cannot attack that player while it holds") — a pure restriction — while REBELLION got a
## formula, its weights and an instruction. The model therefore reasoned WITH dominance (76-91% of every
## diplomacy decision) and merely FORMATTED alliances. Four quantified facts placed on the option itself
## scored 4 hits in 234 decisions, because they had no concept to attach to.
##
## So the check is on SUBSTANCE, not wording: each of the four benefits and the costs must be there.
func _check_rules_explain_what_a_pact_buys() -> void:
	var on := Ruleset.new()
	var txt := LlmPromptBuilder.rules_digest(on)
	for needed in ["ALLIANCES", "SHARED VISION", "GARRISON", "COMBINED ATTACK"]:
		if not needed in txt:
			_fails.append("the rules never mention %s — an alliance still reads as pure restriction"
				% needed)
	# The costs, because a paragraph that only sells the pact is as one-sided as the old sentence was.
	if not "growth room" in txt:
		_fails.append("the rules do not name the price in growth room")
	if not "notice period" in txt:
		_fails.append("the rules do not say leaving is not instant")
	# And the reconnaissance frame, which is what makes 'ally once with the wrong partner' a normal move.
	if not "RECONNAISSANCE" in txt:
		_fails.append("the rules do not say a first pact opens their books")
	# Control: with the diplomacy module OFF none of it may appear (FUT-45 P2 — rules describe only
	# what is switched on, or the model is taught mechanics the game does not have).
	var off := Ruleset.new()
	off.diplomacy = false
	if "ALLIANCES (what a pact actually does)" in LlmPromptBuilder.rules_digest(off):
		_fails.append("the alliance rules appear although the diplomacy module is off")


## ⚠ llama.cpp accepts only [a-zA-Z0-9-] in a GBNF rule name. An underscore does not fail loudly — it
## kills the WHOLE grammar, the request comes back 400, and every turn silently falls through to the
## heuristic. That has happened in this project once already; a rule name is cheap to check offline, and
## the server-side probe (POST the grammar, expect 200) is the manual counterpart.
func _check_grammar_rule_names_are_legal() -> void:
	var st := _state([])
	for label in ["stage1", "stage2"]:
		var g: String = LlmPromptBuilder.stage1_grammar(Ruleset.new(), st) if label == "stage1" \
			else LlmPromptBuilder.stage2_grammar(Ruleset.new())
		for line in g.split("\n"):
			var i := line.find("::=")
			if i <= 0:
				continue
			var name := line.substr(0, i).strip_edges()
			for ch in name:
				var ok: bool = (ch >= "a" and ch <= "z") or (ch >= "A" and ch <= "Z") \
					or (ch >= "0" and ch <= "9") or ch == "-"
				if not ok:
					_fails.append("%s grammar rule '%s' has an illegal character '%s' — llama.cpp "
						% [label, name, ch] + "rejects the whole grammar and every turn falls back "
						+ "to the heuristic, silently")
					break


## ToDo #112 — `seek_ally` must BIND, the way `speak` gates `message`. A field the engine ignores is
## decoration, and the point is to make "stay independent" an answer the model gives rather than the mere
## absence of a proposal — the #95 shape, one end earlier.
func _check_seek_ally_is_binding() -> void:
	var ctl = load("res://scripts/llm_ai_controller.gd").new()
	var st := _state([])
	var body := '"posture":"expand","primary_target_owner":-1,"production_stance":"fighters",' \
		+ '"reason":"x","notes":[],"diplomacy":[{"type":"negotiate","id":"1"}],"speak":false'
	# seek_ally true → the proposal survives (control: without this the check below proves nothing).
	if ctl._parse_diplomacy('{"seek_ally":true,' + body + '}', st).size() != 1:
		_fails.append("a proposal was dropped although seek_ally is true")
	# seek_ally false → it must be dropped, however the model filled the diplomacy list.
	if not ctl._parse_diplomacy('{"seek_ally":false,' + body + '}', st).is_empty():
		_fails.append("a proposal survived although the model said it does not seek an ally — "
			+ "the field is decoration")
	# A missing field keeps the old behaviour, so nothing breaks on a non-grammar path.
	if ctl._parse_diplomacy("{" + body + "}", st).size() != 1:
		_fails.append("omitting seek_ally changed behaviour — old logs and the fallback path break")
	ctl.free()


## ToDo #119 — each diplomacy decision states ITS OWN reason.
##
## ⚠ Measured cause: the doctrine carries ONE `reason` for the whole turn — posture, production and
## diplomacy together — so in 6 of 20 alliance decisions it said nothing about the pact at all. Not
## because the information was missing, but because the turn was about something else. A shared reason
## also gives the citation measure the wrong denominator.
##
## `ally_why` follows the speak/message shape and exists only when the answer is YES: forcing a
## justification out of every "no" would yield boilerplate that looks like thought and is not.
func _check_every_decision_carries_its_own_reason() -> void:
	# ⚠ TWO fixtures: with an open negotiation the queue (3′b) bars new proposals, so `dneg` is absent
	# for the right reason — asking for it there would have failed on the wrong rule.
	var st := _state([{"player_a": 0, "player_b": 1, "status": "active", "id": "al_0"}])
	st["negotiations"] = [{"negotiation_id": "neg_0", "player_a": 2, "player_b": 0,
		"terms": {}, "approved_by": [2], "last_modified_by": 2}]
	var g := LlmPromptBuilder.stage1_grammar(Ruleset.new(), st)
	var free_board := _state([])
	var gneg := LlmPromptBuilder.stage1_grammar(Ruleset.new(), free_board)
	for line in gneg.split("\n"):
		if line.begins_with("dneg") and not "why" in line:
			_fails.append("grammar rule dneg carries no \"why\" — the partner choice stays unexplained")
	for rule in ["dappr", "dterm", "daff"]:
		var found := false
		for line in g.split("\n"):
			if line.begins_with(rule) and "why" in line:
				found = true
		if not found:
			_fails.append("grammar rule %s carries no \"why\" — that decision stays unexplained" % rule)
	if not "ally-why" in g and not "ally_why" in g:
		_fails.append("seek_ally carries no reason when it is yes")
	# The parser must keep it, or the field would be write-only.
	var ctl = load("res://scripts/llm_ai_controller.gd").new()
	var doc := '{"posture":"defend","primary_target_owner":-1,"production_stance":"fighters",' \
		+ '"reason":"x","notes":[],"seek_ally":false,"speak":false,' \
		+ '"diplomacy":[{"type":"affirm","id":"al_0","why":"holds my north flank"}]}'
	var acts: Array = ctl._parse_diplomacy(doc, st)
	if acts.size() != 1 or not "flank" in str(acts[0].get("why", "")):
		_fails.append("the parser dropped the per-action why — got %s" % str(acts))
	ctl.free()


## ToDo #120 — the entry-side pressure must report what CHANGED, not what merely holds.
##
## ⚠ This is the assertion the #112 tests lacked, and its absence is why the defect shipped and survived
## four runs: they only ever checked that pressure APPEARS on a pressed board. It appeared on 182 of 235
## turns and moved `seek_ally` not at all — 6 % yes under pressure, 5 % without, in both arms of
## docs/sim-runs/arms2-pressure-reasons. That is precisely the diagnosis of #106 on the other side.
##
## So the pair below is the real test: the SAME pressed board reports a reason the turn it becomes true and
## says nothing the turn after, when only the state persists. A version that argues from states passes the
## first half and fails the second.
func _check_entry_pressure_reports_a_change_not_a_state() -> void:
	# Two fronts, no room left, dominance sliding — everything the old version argued from.
	var pressed := func() -> Dictionary:
		var st := _state([])
		st["owned_systems"] = [{"position": Vector2(0, 0)}]
		st["known_systems"] = [{"owner_id": 1, "position": Vector2(10, 0)},
			{"owner_id": 2, "position": Vector2(-10, 0)}]
		st["own_dominance"] = 0.70
		return st

	# a) the turn the second front opens -> it is news.
	var opened: Dictionary = pressed.call()
	opened["prev_fronts"] = 1
	opened["prev_free_near"] = 2
	opened["prev_dominance"] = 0.95
	var news: Array = LlmPromptBuilder.alliance_pressure_parts(opened)
	if news.is_empty():
		_fails.append("nothing reported on the turn a second front opened — the pressure has gone silent")
	var joined := " ".join(PackedStringArray(news))
	if not "THIS turn" in joined:
		_fails.append("the reason does not say it is new — got '%s'" % joined)
	if not "0.70" in joined or not "0.95" in joined:
		_fails.append("the slide is not quantified against last turn — got '%s'" % joined)

	# b) ⚠ the SAME board one turn later, nothing changed -> silence. This is the half that fails on the
	# old code, and the reason the test is written as a pair rather than as one board.
	var held: Dictionary = pressed.call()
	held["prev_fronts"] = 2
	held["prev_free_near"] = 0
	held["prev_dominance"] = 0.70
	var still: Array = LlmPromptBuilder.alliance_pressure_parts(held)
	if not still.is_empty():
		_fails.append("a situation that merely PERSISTS was reported as pressure — got %s; that is "
			% str(still) + "wallpaper, not an argument (the measured 77 %-of-turns defect)")

	# c) no history yet (turn 1) must not fire either — -1 means unknown, not "it improved".
	var fresh: Dictionary = pressed.call()
	if not LlmPromptBuilder.alliance_pressure_parts(fresh).is_empty():
		_fails.append("pressure was reported without a previous turn to compare against")


## And an argument for a pact nobody may sign is noise. Both bars are real: the opening gate, and having
## no candidate partner left at all.
func _check_entry_pressure_is_silent_when_it_points_nowhere() -> void:
	var base := func() -> Dictionary:
		var st := _state([])
		st["owned_systems"] = [{"position": Vector2(0, 0)}]
		st["known_systems"] = [{"owner_id": 1, "position": Vector2(10, 0)},
			{"owner_id": 2, "position": Vector2(-10, 0)}]
		st["own_dominance"] = 0.70
		st["prev_fronts"] = 1
		st["prev_free_near"] = 2
		st["prev_dominance"] = 0.95
		return st
	# Control first: on this board it DOES fire, or the two checks below would pass vacuously.
	if LlmPromptBuilder.alliance_pressure_parts(base.call()).is_empty():
		_fails.append("control failed — the reference board reports no pressure, so the bars below prove nothing")
	# Opening gate shut (turn 1).
	var early: Dictionary = base.call()
	early["current_turn"] = 1
	if not LlmPromptBuilder.alliance_pressure_parts(early).is_empty():
		_fails.append("pressure to ally before the opening turn, when no proposal is legal")
	# Every rival already in our bloc -> partner_ids empty.
	var allied: Dictionary = base.call()
	allied["alliances"] = [{"player_a": 0, "player_b": 1, "status": "active", "id": "al_0"},
		{"player_a": 0, "player_b": 2, "status": "active", "id": "al_1"},
		{"player_a": 0, "player_b": 3, "status": "active", "id": "al_2"}]
	if not LlmPromptBuilder.alliance_pressure_parts(allied).is_empty():
		_fails.append("pressure to ally with nobody left to ally with — got %s"
			% str(LlmPromptBuilder.alliance_pressure_parts(allied)))


## ToDo #120 — the notice period has to say what it FORBIDS.
## T58 of arms2-pressure-reasons terminated in order to "exploit the 5t notice period to attack p2's
## weaker systems before they can fully reinforce". _alliance_binds() (AL-23a) bars exactly that. The old
## wording, "breaking still binds you both 5t", was read as a countdown rather than as protection.
func _check_notice_says_what_it_forbids() -> void:
	var st := _state([])
	var al := {"player_a": 0, "player_b": 1, "status": "active", "id": "al_0",
		"formed_turn": 2, "notice_rounds": 5}
	var stakes := LlmPromptBuilder.alliance_stakes(st, al, 1)
	if not "5t" in stakes:
		_fails.append("the notice length is gone from the stakes — got '%s'" % stakes)
	if not ("attack" in stakes and ("NEITHER" in stakes or "neither" in stakes)):
		_fails.append("the notice period does not say that attacking stays barred during it — got '%s'"
			% stakes + "; that is the reading that produced a termination for a window that does not exist")


## ToDo #124 — the ablation switch must hide the LINE and keep the MEASUREMENT.
## The control arm compares seek_ally against a pressure the model never read; if the switch also silenced
## the logging there would be nothing left to compare against, and the arm would look like a clean null.
func _check_ablation_hides_the_line_but_not_the_measurement() -> void:
	var st := _state([])
	st["owned_systems"] = [{"position": Vector2(0, 0)}]
	st["known_systems"] = [{"owner_id": 1, "position": Vector2(10, 0)},
		{"owner_id": 2, "position": Vector2(-10, 0)}]
	st["own_dominance"] = 0.70
	st["prev_fronts"] = 1
	st["prev_free_near"] = 2
	st["prev_dominance"] = 0.95
	# Control first — without pressure on this board the ablation would prove nothing.
	if LlmPromptBuilder.alliance_pressure(st).is_empty():
		_fails.append("control failed — no pressure on the reference board, so the ablation proves nothing")
	OS.set_environment("WRS_ABLATE", "ally_pressure")
	var text := LlmPromptBuilder.alliance_pressure(st)
	var parts: Array = LlmPromptBuilder.alliance_pressure_parts(st)
	OS.set_environment("WRS_ABLATE", "")
	if not text.is_empty():
		_fails.append("the ablation did not remove the line from the prompt — got '%s'" % text)
	if parts.is_empty():
		_fails.append("the ablation also killed the measurement — the control arm would then compare "
			+ "seek_ally against nothing and read as a clean null")
	# ⚠ ...and it must leave NO dangling pointer. arms4-ablate still told the model 213 times to "see
	# PRESSURE TO ALLY" while the section was gone — a reference to something absent can depress the very
	# answer the control arm measures, by confusion rather than by information.
	OS.set_environment("WRS_ABLATE", "ally_pressure")
	var proto_off := LlmPromptBuilder.output_schema(Ruleset.new())
	OS.set_environment("WRS_ABLATE", "")
	var proto_on := LlmPromptBuilder.output_schema(Ruleset.new())
	if "PRESSURE TO ALLY" in proto_off:
		_fails.append("the ablated schema still points at the suppressed section — got a dangling reference")
	if not "PRESSURE TO ALLY" in proto_on:
		_fails.append("control failed — the un-ablated schema lost the pointer too, so the check above "
			+ "would pass for the wrong reason")
	# And it must switch back off, or every later run is silently ablated.
	if LlmPromptBuilder.alliance_pressure(st).is_empty():
		_fails.append("the pressure stayed suppressed after the switch was cleared")


## ToDo #128 — the join tag has to name the RETURN, not only the price.
##
## ⚠ Measured in docs/sim-runs/blocs-ab-al72: an admission was legal on 69 turns across four games and
## happened once. The option existed and went untaken. The tag named the price throughout — how many must
## consent, that a shared win pays 1 point each — and never what the extension is worth. That is the gap
## #110 closed for the pact itself, reappearing one level up.
func _check_join_tag_states_what_it_BUYS() -> void:
	var st := _state([{"player_a": 2, "player_b": 3, "status": "active", "id": "al_0"}])
	st["victory_condition"] = "dom60"
	st["owned_systems"] = [{"owner_id": 0, "production_rate": 2}, {"owner_id": 0, "production_rate": 2}]
	var known: Array = []
	for i in range(3):
		known.append({"owner_id": 2, "production_rate": 2})
	for i in range(2):
		known.append({"owner_id": 3, "production_rate": 2})
	known.append({"owner_id": 1, "production_rate": 2})   # the one who would be left outside
	# ⚠ ToDo #158 — these four NEUTRALS are the test. The line above them used to read "neutral — must NOT
	# count toward the share", and that comment was the bug written down as an assertion: the victory rule
	# divides by ALL map production, unclaimed stars included, so leaving them out of the denominator
	# inflates every share the prompt quotes. Here it is the difference between 88 % and 58 %, i.e. between
	# "you are past the winning line" and "you are below it".
	for i in range(4):
		known.append({"owner_id": -1, "production_rate": 2})
	st["known_systems"] = known
	var tag := LlmPromptBuilder.bloc_join_tag(st, 0, 2)

	# (1) how close the combined bloc already is to the winning threshold, against that threshold.
	if not "60%" in tag:
		_fails.append("the join tag does not state the threshold a shared win needs — got '%s'" % tag)
	# 2 own + 3 (p2) + 2 (p3) = 14 production of 24 seen, neutrals included = 58 %.
	if not "58%" in tag:
		_fails.append("the combined share is wrong or missing (expected 58%% of 24 production, neutrals "
			+ "INCLUDED in the denominator) — got '%s'" % tag)
	# ⚠ REGRESSION GUARD: 88 % is the neutral-blind answer. It must never come back — it put this bloc
	# above the winning line when the true share is below it.
	if "88%" in tag:
		_fails.append("the neutral-blind share (88%%) is back — the denominator is dropping unclaimed "
			+ "systems again, which is how the prompt promised payouts that could not arrive: '%s'" % tag)
	# (2) who is left outside — at four players a trio leaves exactly one, and that is the whole point.
	if not ("p1" in tag and "alone" in tag):
		_fails.append("the tag does not name who would stand alone against the bloc — got '%s'" % tag)

	# ⚠ Control: with conquest there is no threshold to be close to, so none may be quoted — the same
	# discipline LM-92 applies to the OBJECTIVE line (never quote a margin against an outcome the rules
	# do not offer).
	var conq := st.duplicate(true)
	conq["victory_condition"] = "conquest"
	var ctag := LlmPromptBuilder.bloc_join_tag(conq, 0, 2)
	if "needs" in ctag:
		_fails.append("a winning threshold was quoted under conquest, where none exists — got '%s'" % ctag)
	if not "58%" in ctag:
		_fails.append("the combined share vanished with the threshold — it is worth knowing either way")

	# ⚠ ToDo #158 — dom75 on the SAME board. The threshold was a literal in five places and the heuristic's
	# copy had already drifted to a hard 0.6; nothing asked the other modes anything.
	var d75 := st.duplicate(true)
	d75["victory_condition"] = "dom75"
	var tag75 := LlmPromptBuilder.bloc_join_tag(d75, 0, 2)
	if not "75%" in tag75:
		_fails.append("dom75 is not quoted as 75%% — the threshold is not following the victory "
			+ "condition: '%s'" % tag75)
	if not "58%" in tag75:
		_fails.append("the bloc's own share moved with the threshold — it must not: '%s'" % tag75)


## ToDo #130 — the ablation for #128's RETURN half, so the control arm sees the pre-#128 wording exactly.
##
## The claim to be tested is that stating what an extension BUYS is what made the model start taking
## admissions (4 % -> 30 % of the turns where one was legal). That measurement changed TWO things at once,
## player count and this sentence, so it needs an arm with the same board and the sentence removed. The
## ablation must therefore take away the return and NOTHING else — if it also dropped the price half, the
## arm would differ from the pre-#128 build in a second way and prove just as little.
func _check_join_return_ablation_leaves_the_rest_intact() -> void:
	var st := _state([{"player_a": 2, "player_b": 3, "status": "active", "id": "al_0"}])
	st["victory_condition"] = "dom60"
	# ⚠ ToDo #158 — production, or `bloc_share` has nothing to weigh and returns nothing; and NO neutrals
	# here on purpose, which makes this the control for the fixture above: with an all-empire board the
	# production basis and the old system count agree exactly (14 of 16 = 88 %), so the 58 % there is the
	# neutrals and nothing else.
	st["owned_systems"] = [{"owner_id": 0, "production_rate": 2}, {"owner_id": 0, "production_rate": 2}]
	var known: Array = []
	for i in range(3):
		known.append({"owner_id": 2, "production_rate": 2})
	for i in range(2):
		known.append({"owner_id": 3, "production_rate": 2})
	known.append({"owner_id": 1, "production_rate": 2})
	st["known_systems"] = known

	var full := LlmPromptBuilder.bloc_join_tag(st, 0, 2)
	if not ("60%" in full and "88%" in full and "alone" in full):
		_fails.append("control failed — the un-ablated tag has no return to remove, so the check below "
			+ "would pass for the wrong reason: '%s'" % full)
	OS.set_environment("WRS_ABLATE", "join_return")
	var cut := LlmPromptBuilder.bloc_join_tag(st, 0, 2)
	OS.set_environment("WRS_ABLATE", "")

	for gone in ["60%", "88%", "alone"]:
		if gone in cut:
			_fails.append("the ablation left the return in the tag ('%s') — got '%s'" % [gone, cut])
	# ...and it must keep the PRICE, or the arm differs from the pre-#128 build in a second way.
	for kept in ["JOINING", "must consent", "1 point"]:
		if not kept in cut:
			_fails.append("the ablation also removed '%s', which predates #128 — the control arm would "
				% kept + "then test two changes at once: '%s'" % cut)
	# And it must switch back off, or every later call in the process is silently ablated.
	if not "60%" in LlmPromptBuilder.bloc_join_tag(st, 0, 2):
		_fails.append("the return stayed suppressed after the switch was cleared")


## ⚠ ToDo #162 — THE PACT AS THE WALL, now on the way out too.
##
## The heuristic has had `fenced_me_in` since #137 and acts on it (101 of 1021 terminations in
## docs/sim-runs/lead-basis-160, 10 %, spread over the whole game). The LLM had only `TRAP-no-room` at the
## ENTRY: it was warned before signing and never afterwards, so a player fenced in BY the pact learned
## nothing. That is the same asymmetry #148 closed one reason earlier — and the reason it survived is that
## nobody asked the exit side the question the entry side already answers.
func _check_being_fenced_in_is_pressure_too() -> void:
	var board := func(free_x: float, hostile: bool, hist: bool) -> Dictionary:
		var st := _state([{"player_a": 0, "player_b": 1, "status": "active", "id": "al_0",
			"formed_turn": 8}])
		st["current_turn"] = 10
		st["owned_systems"] = [{"position": Vector2(0, 0)}]
		var known: Array = [{"owner_id": 1, "position": Vector2(60, 0)}]
		if hostile:
			known.append({"owner_id": 2, "position": Vector2(70, 0)})
		# The free star sits either in reach or far away; MAX_SYSTEM_DISTANCE is 250.
		known.append({"owner_id": -1, "position": Vector2(free_x, 0), "system_id": 5})
		st["known_systems"] = known
		st["prev_free_near"] = 2
		st["prev_ally"] = {"1": {"ratio": 1.0, "alt": -1}} if hist else {}
		return st

	# a) the room ran out THIS turn and every neighbour left is my ally: the pact IS the wall.
	var walled: Array = LlmPromptBuilder.alliance_break_pressure_parts(board.call(900.0, false, true), 1)
	if not _has(walled, "every neighbour you still border is an ally"):
		_fails.append("fenced in by my own pact and the break pressure says nothing — the entry warns "
			+ "(TRAP-no-room) and the exit stayed silent: %s" % str(walled))

	# b) ⚠ CONTROL: a free star still in reach means there is no wall. Without this the assertion above
	# would be satisfied by a line that simply always fires.
	var roomy: Array = LlmPromptBuilder.alliance_break_pressure_parts(board.call(100.0, false, true), 1)
	if _has(roomy, "every neighbour you still border is an ally"):
		_fails.append("the wall was reported although an unclaimed star is still within reach: %s"
			% str(roomy))

	# c) ⚠ CONTROL: a border that is NOT an ally means the pact is not what stops me — a rival is, and
	# that is a different situation with a different answer.
	var open_front: Array = LlmPromptBuilder.alliance_break_pressure_parts(
		board.call(900.0, true, true), 1)
	if _has(open_front, "every neighbour you still border is an ally"):
		_fails.append("the pact was blamed for the wall although p2 borders me and is no ally: %s"
			% str(open_front))

	# d) ⚠ CONTROL: EVENT-shaped, not standing. With the room already gone last turn there is no news,
	# and a sentence that stands there every turn is the wallpaper #120 removed.
	var stale: Dictionary = board.call(900.0, false, true)
	stale["prev_free_near"] = 0
	if _has(LlmPromptBuilder.alliance_break_pressure_parts(stale, 1),
			"every neighbour you still border is an ally"):
		_fails.append("the wall is reported again although it was already there last turn — that is the "
			+ "wallpaper #120/#123 removed")

	# e) ...but at SIGNATURE it is said once, the #148 rule: a condition true from the start crosses
	# nothing and would otherwise be reported never.
	var fresh: Array = LlmPromptBuilder.alliance_break_pressure_parts(board.call(900.0, false, false), 1)
	if not _has(fresh, "you signed with no unclaimed system left within reach"):
		_fails.append("a pact signed into a dead end says nothing on the turn it is signed — the "
			+ "condition can never become news afterwards: %s" % str(fresh))


## ⚠ ToDo #162 — the endgame line must match the RULESET it is spoken in.
##
## It fired at two survivors and said "it can now take the shared win" without ever asking whether a
## shared win exists. Under AL-75 a bloc of every survivor is a dead end in that ruleset and dissolves at
## once, so the sentence stated the opposite of the rule. The heuristic has answered this correctly since
## AL-62 (`endgame_deadlock`); this is the LLM half.
func _check_the_endgame_line_matches_the_ruleset() -> void:
	var board := func(shared: bool) -> Dictionary:
		var st := _state([{"player_a": 0, "player_b": 1, "status": "active", "id": "al_0",
			"formed_turn": 8}])
		st["current_turn"] = 10
		st["allied_victory"] = shared
		st["victory_condition"] = "dom60"
		st["players_info"] = [{"id": 0, "is_eliminated": false}, {"id": 1, "is_eliminated": false},
			{"id": 2, "is_eliminated": true}]
		st["owned_systems"] = [{"position": Vector2(0, 0), "production_rate": 3}]
		st["known_systems"] = [{"owner_id": 1, "position": Vector2(60, 0), "production_rate": 3},
			{"owner_id": -1, "position": Vector2(100, 0), "system_id": 5, "production_rate": 3}]
		st["prev_ally"] = {"1": {"ratio": 1.0, "alt": -1}}
		return st

	var with_shared: Array = LlmPromptBuilder.alliance_break_pressure_parts(board.call(true), 1)
	if not _has(with_shared, "can now take the shared win"):
		_fails.append("with shared victory ON the two survivors are not told the bloc can take it: %s"
			% str(with_shared))

	var without: Array = LlmPromptBuilder.alliance_break_pressure_parts(board.call(false), 1)
	if _has(without, "can now take the shared win"):
		_fails.append("a shared win was promised in a ruleset that has none — AL-75 dissolves exactly "
			+ "this bloc as a dead end: %s" % str(without))
	if not _has(without, "the game cannot end at all"):
		_fails.append("with no shared win the deadlock is not named, so the model is told nothing about "
			+ "the one situation that cannot resolve itself: %s" % str(without))


## ⚠ ToDo #163 — the counterpart to `endgame_betray`, and the reason it needed a carried `prev_alive`.
##
## "Only three of you are left" is true for the rest of the game once it happens. #120/#123 measured what
## a sentence like that is worth: nothing. The event is the field NARROWING, so the line reports the turn
## somebody was eliminated and is silent afterwards — which is exactly what the controls below assert, and
## without them this would pass for a line that simply always fires.
func _check_the_field_narrowing_is_an_event() -> void:
	var board := func(alive: int, prev_alive: int, shared: bool) -> Dictionary:
		var st := _state([{"player_a": 0, "player_b": 1, "status": "active", "id": "al_0",
			"formed_turn": 4}])
		st["current_turn"] = 10
		st["allied_victory"] = shared
		st["prev_alive"] = prev_alive
		var infos: Array = []
		for i in range(4):
			infos.append({"id": i, "is_eliminated": i >= alive})
		st["players_info"] = infos
		st["owned_systems"] = [{"position": Vector2(0, 0)}]
		st["known_systems"] = [{"owner_id": 1, "position": Vector2(60, 0)},
			{"owner_id": -1, "position": Vector2(100, 0), "system_id": 5}]
		st["prev_ally"] = {"1": {"ratio": 1.0, "alt": -1}}
		return st

	const NEEDLE := "a player was eliminated this turn"
	# a) the table dropped from four to three, no shared win: exactly one of them can win.
	if not _has(LlmPromptBuilder.alliance_break_pressure_parts(board.call(3, 4, false), 1), NEEDLE):
		_fails.append("the field narrowed to three with no shared win and the pact says nothing — the "
			+ "heuristic has betrayed on this board since AL-62")
	# b) ⚠ CONTROL: the same three survivors one turn later are NOT news.
	if _has(LlmPromptBuilder.alliance_break_pressure_parts(board.call(3, 3, false), 1), NEEDLE):
		_fails.append("the line stands although nobody was eliminated this turn — that is precisely the "
			+ "wallpaper #120/#123 removed, and it would stand until the game ends")
	# c) ⚠ CONTROL: with a shared win available the situation is a different one and has its own line.
	if _has(LlmPromptBuilder.alliance_break_pressure_parts(board.call(3, 4, true), 1), NEEDLE):
		_fails.append("a solo-win-only argument was made in a ruleset that pays for sharing")
	# d) ⚠ CONTROL: no history (a save from before this change) must report nothing, not everything.
	var no_hist: Dictionary = board.call(3, -1, false)
	if _has(LlmPromptBuilder.alliance_break_pressure_parts(no_hist, 1), NEEDLE):
		_fails.append("with no carried history the line fired anyway — -1 must read as `unknown`, never "
			+ "as `it just happened`")


func _has(parts: Array, needle: String) -> bool:
	for p in parts:
		if needle in str(p):
			return true
	return false


## ⚠ ToDo #168 — JEDER Ablationsschalter muss seine Zeile auch wirklich entfernen.
##
## Fünf Prompt-Änderungen (#148, #157, #162, #163, #165 und #139s Marke) warten auf einen Verhaltenslauf
## am Modell. Der braucht je einen Arm ohne die Zeile — und ein Schalter, der nichts tut, macht aus dem
## Lauf zwei identische Arme, deren Nullergebnis dann als „die Zeile wirkt nicht" gelesen würde. Genau die
## Verwechslung, die #156 an `entry_coherence` gekostet hat: dort war die halbe Änderung nie ausgeführt.
##
## Jeder Fall prüft BEIDE Richtungen: ohne Schalter da, mit Schalter weg.
func _check_every_ablation_switch_actually_bites() -> void:
	var al: Array = [{"player_a": 0, "player_b": 1, "status": "active", "id": "al_0",
		"formed_turn": 8, "notice_rounds": 3}]
	var mine := Vector2(0, 0)

	# 1) sig_lines — die Einmalzeile bei Vertragsschluss (#148). Kein `prev_ally` = frischer Pakt.
	var sig := _state(al)
	sig["current_turn"] = 10
	sig["prev_ally"] = {}
	sig["owned_systems"] = [{"position": mine}, {"position": mine + Vector2(10, 0)}]
	sig["known_systems"] = [
		{"owner_id": 1, "position": mine + Vector2(60, 0)},
		{"owner_id": 1, "position": mine + Vector2(70, 0)},
		{"owner_id": 1, "position": mine + Vector2(80, 0)},
		{"owner_id": 2, "position": mine + Vector2(300, 0)}]
	_ablation_case("sig_lines", "already larger than you",
		func(): return str(LlmPromptBuilder.alliance_break_pressure_parts(sig, 1)))

	# 2) hold_return — der Ertrag des Haltens am bestehenden Pakt (#157).
	var hold := _state(al)
	hold["current_turn"] = 10
	hold["allied_victory"] = true
	hold["victory_condition"] = "dom60"
	hold["owned_systems"] = [{"position": mine, "production_rate": 3}]
	hold["known_systems"] = [{"owner_id": 1, "position": mine + Vector2(60, 0), "production_rate": 3}]
	_ablation_case("hold_return", "of the %d turns it must" % ShipTypes.SHARED_WIN_MIN_HOLD_TURNS,
		func(): return LlmPromptBuilder.alliance_stakes(hold, hold["alliances"][0], 1))

	# 3) fence_pressure — der Pakt als Wand (#162).
	var fence := _state(al)
	fence["current_turn"] = 10
	fence["prev_free_near"] = 2
	fence["prev_ally"] = {"1": {"ratio": 1.0, "alt": -1}}
	fence["owned_systems"] = [{"position": mine}]
	fence["known_systems"] = [{"owner_id": 1, "position": mine + Vector2(60, 0)},
		{"owner_id": -1, "position": Vector2(900, 0), "system_id": 5}]
	_ablation_case("fence_pressure", "every neighbour you still border is an ally",
		func(): return str(LlmPromptBuilder.alliance_break_pressure_parts(fence, 1)))

	# 4) narrowing — das Feld schrumpft (#163).
	var narrow := _state(al)
	narrow["current_turn"] = 10
	narrow["allied_victory"] = false
	narrow["prev_alive"] = 4
	narrow["prev_ally"] = {"1": {"ratio": 1.0, "alt": -1}}
	narrow["players_info"] = [{"id": 0, "is_eliminated": false}, {"id": 1, "is_eliminated": false},
		{"id": 2, "is_eliminated": false}, {"id": 3, "is_eliminated": true}]
	narrow["owned_systems"] = [{"position": mine}]
	narrow["known_systems"] = [{"owner_id": 1, "position": mine + Vector2(60, 0)},
		{"owner_id": -1, "position": mine + Vector2(100, 0), "system_id": 5}]
	_ablation_case("narrowing", "a player was eliminated this turn",
		func(): return str(LlmPromptBuilder.alliance_break_pressure_parts(narrow, 1)))

	# 5–7) die drei Marken an der Partner-Option (#148 Urteil, #165 Angreifer, #139 Ablehnung).
	var opt := {"player_id": 0, "current_turn": 30,
		"owned_systems": [{"position": mine}],
		"known_systems": [
			{"owner_id": 1, "position": mine + Vector2(60, 0), "seen_turn": 30},
			{"owner_id": 1, "position": mine + Vector2(70, 0), "seen_turn": 30},
			{"owner_id": 1, "position": mine + Vector2(80, 0), "seen_turn": 30},
			{"owner_id": -1, "position": mine + Vector2(-40, 0), "seen_turn": 30, "system_id": 9,
				"production_rate": 5}],
		"relations": [{"a": 1, "t": 0, "attacks": 2, "systems_taken": 1, "betrayals": [],
			"gifts": 0, "last_turn": 26}],
		"new_ai_state": {"refused_by": {1: 26}}}
	# ⚠ `trap_outgrown` retired with the verdict itself (#177) — the switch and the token are both gone.
	for pair in [["aggressor_mark", "hit-me"],
			["refusal_mark", "said-no"]]:
		_ablation_case(str(pair[0]), str(pair[1]),
			func(): return LlmPromptBuilder.partner_situation(opt, 1))


## Beide Richtungen für einen Schalter: ohne ihn muss `needle` da sein, mit ihm weg.
func _ablation_case(sw: String, needle: String, produce: Callable) -> void:
	OS.set_environment("WRS_ABLATE", "")
	var on: String = str(produce.call())
	if not needle in on:
		_fails.append("Kontrolle fehlgeschlagen: '%s' erscheint ohne Ablation gar nicht (%s) — der Fall "
			% [needle, sw] + "wird vom Brett nicht ausgelöst, der Schaltertest prüft dann nichts: %s"
			% on.substr(0, 160))
	OS.set_environment("WRS_ABLATE", sw)
	var off: String = str(produce.call())
	OS.set_environment("WRS_ABLATE", "")
	if needle in off:
		_fails.append("WRS_ABLATE=%s entfernt '%s' NICHT — ein Arm ohne die Zeile wäre mit dem Arm mit "
			% [sw, needle] + "ihr identisch, und das Nullergebnis läse sich als 'die Zeile wirkt nicht'")
