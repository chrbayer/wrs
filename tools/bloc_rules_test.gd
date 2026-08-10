extends SceneTree

## FUT-49 §8 Stufe 3 — blocs: the shared-win rule and the bloc-aware revolt check.
##
## Two rules that must give the SAME answer to "is a bloc one entity or a set of members" — today they
## disagree, and that disagreement is the loophole: the shared win already sums both partners' production
## while rebellion counts each player alone, so an alliance is a revolt-avoidance tool.
##
## Every case carries its control, because both rules are easy to satisfy vacuously — a victory rule that
## lets EVERY bloc win passes "the passenger wins", and a revolt check that never fires passes "the minnow
## is not torn apart".
##
## Run:  godot --headless --script res://tools/bloc_rules_test.gd

const MainScript = preload("res://scripts/main.gd")

var _fails: Array[String] = []


func _init() -> void:
	_check_pairwise_mode_allows_one_partner_only()
	_check_blocs_grow_by_recruitment_not_by_merger()
	_check_every_refusal_names_its_reason()
	_check_blocs_depend_on_diplomacy()
	_check_bloc_membership()
	_check_shared_win_is_combined_only()
	_check_revolt_sees_the_bloc()
	_check_a_bloc_can_reach_the_revolt_line()
	_check_stats_show_the_whole_bloc()
	_check_the_cap_is_gone_but_the_other_rules_are_not()
	_check_without_shared_victory_the_total_bloc_is_barred_and_dissolved()
	_check_victory_sees_the_bloc()
	_check_shared_win_needs_the_bloc_to_have_STOOD()
	_check_total_bloc_needs_a_confirmation_round()
	_check_leaving_does_not_deny_the_others_their_win()
	if _fails.is_empty():
		print("[bloc] RESULT PASS — membership, shared win, revolts, stats, the cap and its dissolution")
		quit(0)
		return
	for f in _fails:
		print("[bloc] FAIL — %s" % f)
	print("[bloc] RESULT FAIL")
	quit(1)


## A bloc is the connected component: A-B and B-C means A, B and C are one bloc, while a dissolved pact
## does not connect anything.
func _check_bloc_membership() -> void:
	var g = MainScript.new()
	g.player_count = 4
	g.alliances = [
		{"id": "al_0", "player_a": 0, "player_b": 1, "status": "active"},
		{"id": "al_1", "player_a": 1, "player_b": 2, "status": "active"},
		{"id": "al_2", "player_a": 2, "player_b": 3, "status": "dissolved"},
	]
	if g._bloc_members(0) != [0, 1, 2]:
		_fails.append("chained pacts should form one bloc [0,1,2] — got %s" % str(g._bloc_members(0)))
	if g._bloc_members(3) != [3]:
		_fails.append("a dissolved pact still connects — p3 got %s" % str(g._bloc_members(3)))
	# Control: without any pact everyone is their own bloc, or the closure would be meaningless.
	g.alliances = []
	if g._bloc_members(0) != [0]:
		_fails.append("with no alliances a player should be its own bloc — got %s" % str(g._bloc_members(0)))
	g.free()


## 3b: the ONLY condition is combined share over the threshold. No member floor — see the comment on
## _bloc_may_win for why the passenger is deliberately allowed through.
func _check_shared_win_is_combined_only() -> void:
	var g = MainScript.new()
	# Four players, threshold 0.60.
	# Case 1: 40 % + 25 % = 65 % — over the threshold, evenly carried.
	if not g._bloc_may_win([0, 1], {0: 40.0, 1: 25.0, 2: 20.0, 3: 15.0}, 100.0, 0.60, 4, 9):
		_fails.append("a bloc summing over the threshold cannot win")
	# Case 2: 57 % + 3 % = 60 % — the passenger case, and it MUST win. Whoever holds 3 % negotiated a
	# point they had no other route to; the giant collects the same single point and is meant to resent it.
	if not g._bloc_may_win([0, 1], {0: 57.0, 1: 3.0, 2: 20.0, 3: 20.0}, 100.0, 0.60, 4, 9):
		_fails.append("the passenger was refused — a floor has crept back into the rule")
	# Case 3 (the control that keeps case 2 from passing vacuously): one point short of the threshold.
	if g._bloc_may_win([0, 1], {0: 56.0, 1: 3.0, 2: 21.0, 3: 20.0}, 100.0, 0.60, 4, 9):
		_fails.append("a bloc under the combined threshold still won")
	# Case 4: three members, none of them near a quarter alone, but together over the line.
	if not g._bloc_may_win([0, 1, 2], {0: 24.0, 1: 20.0, 2: 18.0, 3: 38.0}, 100.0, 0.60, 4, 9):
		_fails.append("a three-member bloc over the threshold cannot win")
	# A single player is not a bloc — the solo path handles that.
	if g._bloc_may_win([0], {0: 90.0}, 100.0, 0.60, 4, 9):
		_fails.append("a one-member 'bloc' won through the shared-win rule")
	g.free()


## 3c: the revolt check measures the BLOC. The control that matters is the minnow: it must feel pressure
## (the loophole is closed) but clearly less than the giant (it is not torn apart for someone else's size).
func _check_revolt_sees_the_bloc() -> void:
	var g = MainScript.new()
	g.player_count = 4
	# Same board twice, once allied and once not — everything else identical.
	var powers := {0: 300.0, 1: 60.0, 2: 60.0, 3: 60.0}
	var avg: float = (300.0 + 60.0 + 60.0 + 60.0) / 4.0
	g.alliances = []
	var solo_giant: float = _ratio(g, 0, powers, avg)
	var solo_minnow: float = _ratio(g, 1, powers, avg)
	g.alliances = [{"id": "al_0", "player_a": 0, "player_b": 1, "status": "active"}]
	var allied_giant: float = _ratio(g, 0, powers, avg)
	var allied_minnow: float = _ratio(g, 1, powers, avg)

	if allied_giant < solo_giant - 0.001:
		_fails.append("allying LOWERED the giant's revolt pressure (%.2f -> %.2f) — the loophole is open" % [
			solo_giant, allied_giant])
	if allied_minnow <= solo_minnow:
		_fails.append("the minnow feels no extra pressure from riding with a giant (%.2f -> %.2f)" % [
			solo_minnow, allied_minnow])
	if allied_minnow >= allied_giant:
		_fails.append("the minnow carries as much as the giant (%.2f vs %.2f) — share weighting is not applied" % [
			allied_minnow, allied_giant])
	# Control: a solo player must be completely unaffected by the new code path.
	g.alliances = []
	if not is_equal_approx(_ratio(g, 2, powers, avg), solo_minnow):
		_fails.append("an unallied player's ratio changed — the bloc path does not reduce to the old formula")
	g.free()


## Calls the REAL producer, so the test cannot drift from the rule it guards.
func _ratio(g, pid: int, powers: Dictionary, avg: float) -> float:
	return g._revolt_pressure(pid, powers, avg)


## 3d: the statistics chapter has to show the BLOC, not the viewer's direct partners. The two were
## indistinguishable while one alliance per player was the rule; since 3a a chain is reachable, and the
## old version would have shown A a two-member bloc that leaves C out — understating the very
## concentration the chapter exists to measure.
func _check_stats_show_the_whole_bloc() -> void:
	var g = MainScript.new()
	g.player_count = 4
	g.alliances = [
		{"id": "al_0", "player_a": 0, "player_b": 1, "status": "active"},
		{"id": "al_1", "player_a": 1, "player_b": 2, "status": "active"},
	]
	var st: Dictionary = g._build_stats_bloc(0)
	if st.is_empty() or st.get("members", []) != [0, 1, 2]:
		_fails.append("stats show %s instead of the whole bloc [0,1,2]" % str(st.get("members", "nothing")))
	# Control: an unallied player has no bloc chapter at all, or the check above proves nothing.
	g.alliances = []
	if not g._build_stats_bloc(0).is_empty():
		_fails.append("an unallied player got a bloc chapter")
	g.free()


## ToDo #132 — the cap is GONE: a bloc may now hold every active player. What used to be forbidden is
## priced instead (SHARED_WIN_MIN_HOLD_TURNS plus a confirmation round), so the negotiation rule must let
## it through. Both directions matter: the same-bloc rule and the notice rule still bite, or "everything
## is allowed now" would pass this just as well.
func _check_the_cap_is_gone_but_the_other_rules_are_not() -> void:
	var four := [0, 1, 2, 3]
	var trio := [{"id": "al_0", "player_a": 0, "player_b": 1, "status": "active"},
		{"id": "al_1", "player_a": 1, "player_b": 2, "status": "active"},
		{"id": "al_2", "player_a": 0, "player_b": 2, "status": "active"}]
	# The last free player may now join, making the bloc total. That is the whole point of #132.
	if not AllianceRules.may_negotiate(3, 2, trio, four):
		_fails.append("the last free player was refused — the AL-01b cap is still in force")
	# ...but two members of the SAME bloc still have nothing to negotiate.
	if AllianceRules.may_negotiate(0, 1, trio, four):
		_fails.append("two members of one bloc were offered a pact")
	# ...and a bloc serving notice still takes nobody in (Stufe 3'c).
	var leaving := [{"id": "al_0", "player_a": 0, "player_b": 1, "status": "terminating",
		"notice_rounds": 3}]
	if AllianceRules.may_negotiate(2, 0, leaving, four):
		_fails.append("a bloc under notice admitted a newcomer")


## V-07 has to be reachable from the VICTORY CHECK, not just from its own unit test. It was not: the
## check summed exactly two players out of a pairwise alliance, so _bloc_may_win had no caller at all.
func _check_victory_sees_the_bloc() -> void:
	var g = _dom_game([0, 0, 1, 2], [2.0, 2.0, 2.0, 2.0])   # p0 holds 2 stars, p1 and p2 one each
	g.current_turn = 20
	g.alliances = [
		{"id": "al_0", "player_a": 0, "player_b": 1, "status": "active", "formed_turn": 2},
		{"id": "al_1", "player_a": 1, "player_b": 2, "status": "active", "formed_turn": 2},
		# ToDo #132: 0-2 belongs here — a real bloc of three is a CLIQUE (pairs_to_negotiate signs every
		# cross pair), and the win now asks for that. The chain this fixture used to carry could not occur
		# in a game.
		{"id": "al_2", "player_a": 0, "player_b": 2, "status": "active", "formed_turn": 2},
	]
	# ToDo #132: this bloc holds every survivor, so besides standing long enough it also needs its
	# confirmation round behind it. Recorded a turn earlier — the scenario is "they have been allied for
	# ages and nobody objected", not "it became total this instant".
	g._total_bloc_since = 19
	# All four systems are owned by the bloc of three → 100 % ≥ 60 %.
	var r: Dictionary = g._victory_result("dom60", true)
	if int(r["winner"]) < 0 or (r["allies"] as Array).size() != 2:
		_fails.append("a bloc of three holding the whole map did not win — got %s" % str(r))
	# Control: with shared victory OFF the same board has no winner at all.
	if int(g._victory_result("dom60", false)["winner"]) >= 0:
		_fails.append("a shared win was awarded although allied victory is off")
	g.free()


## ToDo #132 — the shared win is PRICED now, not forbidden. Two prices, both asserted here.
##
## ⚠ This replaces the AL-01b dissolution test. That rule forbade a bloc holding every survivor outright;
## it was sound about the danger (100 % of production meets any threshold the instant the pact is signed)
## and wrong about the remedy, because forbidding the move also removed the betrayal decision AL-69/LM-45
## exist for (#116) and locked the bloc module out entirely at four players (#127).
func _check_shared_win_needs_the_bloc_to_have_STOOD() -> void:
	var g = _dom_game([0, 1, 2], [3.0, 3.0, 1.0])   # p0+p1 hold 6 of 7 — over the dom60 threshold
	g.current_turn = 20
	g.alliances = [{"id": "al_0", "player_a": 0, "player_b": 1, "status": "active", "formed_turn": 2}]
	var r: Dictionary = g._victory_result("dom60", true)
	if int(r["winner"]) < 0:
		_fails.append("a bloc that has stood 18 turns and holds the map did not win — got %s" % str(r))
	# ⚠ The same board with a pact signed THIS turn must not pay. This is the half the old cap handled by
	# forbidding the pact; a check that only asserts the first half passes on a build with no hold at all.
	g.alliances[0]["formed_turn"] = g.current_turn
	if int(g._victory_result("dom60", true)["winner"]) >= 0:
		_fails.append("a bloc signed this very turn won at once — the hold is not being applied")
	# And the youngest pact governs: an old pair that admits a third cannot cash in on the old pact's age.
	g.alliances = [
		{"id": "al_0", "player_a": 0, "player_b": 1, "status": "active", "formed_turn": 2},
		{"id": "al_1", "player_a": 0, "player_b": 2, "status": "active", "formed_turn": 20},
		{"id": "al_2", "player_a": 1, "player_b": 2, "status": "active", "formed_turn": 20}]
	if int(g._victory_result("dom60", true)["winner"]) >= 0:
		_fails.append("a fresh admission cashed in on the OLD pact's age — bloc_age must take the youngest")
	g.free()


## And once the bloc holds EVERY survivor, one more decision round has to pass. Nobody chose that moment:
## it arrives because somebody else was eliminated. The round is where the keep-or-break call (#117) gets
## made, and one `terminate` vetoes the win by dropping that pact out of intact_bloc_members.
func _check_total_bloc_needs_a_confirmation_round() -> void:
	var g = _dom_game([0, 1], [2.0, 2.0])          # p0 and p1 are the whole field
	g.current_turn = 30
	g.alliances = [{"id": "al_0", "player_a": 0, "player_b": 1, "status": "active", "formed_turn": 2}]
	g._update_total_bloc_state()                    # becomes total NOW
	if g._total_bloc_since != 30:
		_fails.append("the turn the bloc became total was not recorded — got %s" % str(g._total_bloc_since))
	if int(g._victory_result("dom60", true)["winner"]) >= 0:
		_fails.append("the total bloc won in the same turn it became total — no round to object in")
	# One round later, nobody having objected: it pays.
	g.current_turn = 31
	g._update_total_bloc_state()
	if int(g._victory_result("dom60", true)["winner"]) < 0:
		_fails.append("the total bloc did not win after its confirmation round, although nobody objected")
	g.free()


## ToDo #132 — LEAVING IS PERSONAL. It removes you from the payout; it does not deny it to the others.
##
## ⚠ This replaces an assertion that had it backwards. I first told the story as "terminate vetoes the
## shared win", then built a rule making that true at every bloc size — which is precisely wrong: the
## decision each member faces is "do I stay in", not "do I dissolve this". Whoever walks out takes their
## own share off the table and hands the rest a bigger one; they cannot hold the others hostage.
##
## The engine already worked this way — `_hotseat_alliance_terminate` puts EVERY pact of the leaver under
## notice, so the leaver drops out of the active graph and the remaining members keep their clique. What
## was wrong was my test, which hand-built a state the game cannot produce (one pact terminating while its
## siblings stay active) and then a rule to handle it.
func _check_leaving_does_not_deny_the_others_their_win() -> void:
	# p0, p1, p2 in a clique; p0+p1 alone already hold 4 of 5 production, so the pair can win without p2.
	var g = _dom_game([0, 0, 1, 1, 2], [2.0, 2.0, 2.0, 2.0, 2.0])
	g.current_turn = 30
	g.alliances = [
		{"id": "al_0", "player_a": 0, "player_b": 1, "status": "active", "formed_turn": 2},
		{"id": "al_1", "player_a": 1, "player_b": 2, "status": "active", "formed_turn": 2},
		{"id": "al_2", "player_a": 0, "player_b": 2, "status": "active", "formed_turn": 2}]
	# Control: intact, all three share it.
	var r: Dictionary = g._victory_result("dom60", true)
	if int(r["winner"]) < 0 or (r["allies"] as Array).size() != 2:
		_fails.append("control failed — the intact trio does not win, so the walk-out proves nothing")
	# p2 walks out. Bloc-wide, the way the engine does it: every pact of the leaver goes under notice.
	for al in g.alliances:
		if int(al["player_a"]) == 2 or int(al["player_b"]) == 2:
			al["status"] = "terminating"
			al["terminated_by"] = 2
	var r2: Dictionary = g._victory_result("dom60", true)
	if int(r2["winner"]) < 0:
		_fails.append("p0 and p1 lost their win because p2 walked out — leaving must not be a veto over "
			+ "the others, only over your own share")
	var winners: Array = [int(r2["winner"])] + (r2["allies"] as Array)
	if 2 in winners:
		_fails.append("the player who walked out was still paid — got %s" % str(winners))
	if winners.size() != 2:
		_fails.append("the remaining pair did not win as a pair — got %s" % str(winners))
	g.free()


## A board of `owners.size()` systems with the given owners and production rates. Enough for the victory
## decision and the cap, which look only at systems, fleets and alliances.
func _dom_game(owners: Array, prods: Array):
	var g = MainScript.new()
	g.player_count = 4
	g.current_turn = 20
	g.alliances = []
	g.alliance_negotiations = []
	g._game_logger = load("res://scripts/game_logger.gd").new()
	var sys_script = load("res://scripts/star_system.gd")
	for i in range(owners.size()):
		var sys = sys_script.new()
		sys.system_id = i
		sys.owner_id = int(owners[i])
		sys.production_rate = float(prods[i])
		g.systems.append(sys)
	return g


## FUT-49 / ToDo #126 — with the bloc module OFF an alliance is strictly pairwise.
##
## This is the switch FUT-49 Stufe 3 never had to argue against: everything else about a pact stays
## identical (terms, notice period, shared vision, shared win), so blocs-on against blocs-off isolates
## exactly one question — does letting alliances GROW make them a decision, or only a bigger version of
## the same one? Both directions are asserted; a flag that blocked everything would pass a one-sided check
## just as well as one that blocked nothing.
func _check_pairwise_mode_allows_one_partner_only() -> void:
	var four: Array = [0, 1, 2, 3]
	var pair: Array = [{"player_a": 0, "player_b": 1, "status": "active", "id": "al_0"}]

	# Free players may still pair up — the module removes GROWTH, not alliances.
	if not AllianceRules.may_negotiate(2, 3, pair, four, false):
		_fails.append("pairwise mode refused a pact between two UNALLIED players — it removed alliances, "
			+ "not just their growth")
	# ...but nobody may take a second partner, from either side.
	if AllianceRules.may_negotiate(2, 1, pair, four, false):
		_fails.append("pairwise mode let p2 join an already-allied p1")
	if AllianceRules.may_negotiate(0, 2, pair, four, false):
		_fails.append("pairwise mode let the allied p0 take a second partner")
	# ⚠ Control: the SAME board with blocs on must allow exactly that, or the check above proves nothing
	# about the flag — only that the board happens to be barred for some other reason.
	if not AllianceRules.may_negotiate(2, 1, pair, four, true):
		_fails.append("control failed — with blocs ON the same join is refused, so the pairwise "
			+ "assertions above are not about the flag")
	# A pact under notice still counts as one: leaving is not a free slot until it has actually dissolved.
	var leaving: Array = [{"player_a": 0, "player_b": 1, "status": "terminating", "id": "al_0",
		"notice_rounds": 3}]
	if AllianceRules.may_negotiate(0, 2, leaving, four, false):
		_fails.append("pairwise mode treated a pact under notice as a free slot — the notice period binds "
			+ "(AL-23a), so the partner is not free yet")


## And the dependency has to hold: no diplomacy → no blocs.
func _check_blocs_depend_on_diplomacy() -> void:
	var r := Ruleset.new()
	r.diplomacy = false
	r.blocs = true
	r.normalize()
	if r.blocs:
		_fails.append("blocs survived diplomacy being switched off")
	if not "blocs" in Ruleset.KEYS:
		_fails.append("blocs is missing from KEYS — it would not survive save/load or the wire")


## FUT-49 / ToDo #131 — a bloc grows by RECRUITMENT, never by MERGER.
##
## Measured before deciding: one bloc-to-bloc merge against six single admissions across nine games, and
## the one that happened produced a four-of-five shared win at T14. The cost is multiplicative (m*n
## bilateral negotiations against k for an admission) and it was the sole source of ToDo #103, the clash
## of two notice periods. All three directions are asserted, because a condition that refused everything
## would satisfy the merge check just as well as one that refuses only merges.
func _check_blocs_grow_by_recruitment_not_by_merger() -> void:
	var five: Array = [0, 1, 2, 3, 4]
	var two_pairs: Array = [
		{"player_a": 0, "player_b": 1, "status": "active", "id": "al_0"},
		{"player_a": 2, "player_b": 3, "status": "active", "id": "al_1"}]

	# The merge itself — both sides already bound.
	if AllianceRules.may_negotiate(0, 2, two_pairs, five):
		_fails.append("two blocs were allowed to merge — a bloc must grow by recruitment only")
	# ...but recruiting the free player must still work, from either direction.
	if not AllianceRules.may_negotiate(0, 4, two_pairs, five):
		_fails.append("a bloc was refused a FREE applicant — the rule cut recruitment, not just merging")
	if not AllianceRules.may_negotiate(4, 2, two_pairs, five):
		_fails.append("a free applicant was refused when applying to a bloc")
	# ...and two unattached players must still be able to pair up at all.
	var one_pair: Array = [{"player_a": 0, "player_b": 1, "status": "active", "id": "al_0"}]
	if not AllianceRules.may_negotiate(2, 3, one_pair, five):
		_fails.append("two free players were refused a fresh pact")

	# ⚠ A pact under notice still BINDS (AL-23a), so its holder is not a free applicant yet — otherwise
	# giving notice would be a way to merge one turn early.
	var leaving: Array = [
		{"player_a": 0, "player_b": 1, "status": "terminating", "id": "al_0", "notice_rounds": 3},
		{"player_a": 2, "player_b": 3, "status": "active", "id": "al_1"}]
	if AllianceRules.may_negotiate(0, 2, leaving, five):
		_fails.append("a member serving notice counted as free, so giving notice merges a turn early")

	# has_partner is the named rule now; both states must read correctly or the checks above are luck.
	if not AllianceRules.has_partner(0, two_pairs) or AllianceRules.has_partner(4, two_pairs):
		_fails.append("has_partner misreads who is bound")
	if not AllianceRules.has_partner(0, leaving):
		_fails.append("has_partner treats a pact under notice as gone — AL-23a says it still binds")


## ToDo #135 — with shared victory OFF the total bloc is a DEAD END, not an outcome, and is treated as one.
##
## ⚠ #132 deleted the dissolution outright and left this case able to deadlock for ever: no shared win
## exists to take, AL-21 forbids allies from fighting, so the clock just ran out. The two halves below are
## the repair, and both are needed — barring the formation does not help when ELIMINATION brings the state
## about with nobody doing anything.
func _check_without_shared_victory_the_total_bloc_is_barred_and_dissolved() -> void:
	var four := [0, 1, 2, 3]
	var trio := [{"id": "al_0", "player_a": 0, "player_b": 1, "status": "active"},
		{"id": "al_1", "player_a": 1, "player_b": 2, "status": "active"},
		{"id": "al_2", "player_a": 0, "player_b": 2, "status": "active"}]
	# Half one: the pact that would make the bloc total is refused when there is no shared win to earn.
	if AllianceRules.may_negotiate(3, 2, trio, four, true, false):
		_fails.append("without shared victory the last free player could still join — that bloc can never "
			+ "win and nobody could ever attack out of it")
	# ⚠ Control: the SAME move is allowed with shared victory on (#132). Without this the assertion above
	# would pass just as well on a build that barred everything.
	if not AllianceRules.may_negotiate(3, 2, trio, four, true, true):
		_fails.append("control failed — with shared victory ON the same join is refused, so the bar above "
			+ "is not about allied_victory")

	# Half two: brought about by ELIMINATION, it dissolves at once — no notice period, no terminator.
	var g = _dom_game([0, 1], [2.0, 2.0])
	g.game_allied_victory = false
	g.current_turn = 30
	g.alliances = [{"id": "al_0", "player_a": 0, "player_b": 1, "status": "active", "formed_turn": 2,
		"notice_rounds": 5, "terminated_by": -1, "termination_turn": -1}]
	g.alliance_negotiations = [{"negotiation_id": "neg_0", "player_a": 0, "player_b": 1,
		"terms": {}, "approved_by": []}]
	g._dissolve_total_bloc()
	if str(g.alliances[0]["status"]) != "dissolved":
		_fails.append("the dead-end bloc was not dissolved — status %s" % str(g.alliances[0]["status"]))
	if not g.alliance_negotiations.is_empty():
		_fails.append("pending talks survived the dissolution")
	# ⚠ Control: with shared victory ON the same board must be left ALONE — that bloc is an outcome now,
	# and dissolving it would take away the very win #132 built.
	var h = _dom_game([0, 1], [2.0, 2.0])
	h.game_allied_victory = true
	h.current_turn = 30
	h.alliances = [{"id": "al_0", "player_a": 0, "player_b": 1, "status": "active", "formed_turn": 2}]
	h._dissolve_total_bloc()
	if str(h.alliances[0]["status"]) != "active":
		_fails.append("a bloc was dissolved although shared victory is ON — it should be earning the win")
	g.free()
	h.free()


## ToDo #138 — a refused negotiation has to say WHICH rule refused it.
##
## ⚠ Every one of these was a silent `return`, and silence is exactly how #45 stayed invisible while 97 %
## of 534 proposals died. It is also why the current heuristic investigation is stuck: an AI proposing into
## a wall looks identical to an AI that never proposes. The boolean form must stay in lockstep with the
## reasons, or the two drift and the log starts lying.
func _check_every_refusal_names_its_reason() -> void:
	var four := [0, 1, 2, 3]
	var cases := {
		"same_bloc": [{"id": "a0", "player_a": 0, "player_b": 1, "status": "active"}],
		"bloc_under_notice": [{"id": "a0", "player_a": 0, "player_b": 2, "status": "terminating",
			"notice_rounds": 3}],
	}
	# same_bloc: 0 and 1 are already partners.
	if AllianceRules.negotiate_block_reason(0, 1, cases["same_bloc"], four) != "same_bloc":
		_fails.append("a pact inside one bloc was refused without naming same_bloc — got '%s'"
			% AllianceRules.negotiate_block_reason(0, 1, cases["same_bloc"], four))
	# bloc_under_notice: 0 is serving notice, so it takes nobody in.
	if AllianceRules.negotiate_block_reason(0, 1, cases["bloc_under_notice"], four) != "bloc_under_notice":
		_fails.append("a bloc serving notice refused without naming bloc_under_notice")
	# merger: both sides bound (#131).
	var merge := [{"id": "a0", "player_a": 0, "player_b": 1, "status": "active"},
		{"id": "a1", "player_a": 2, "player_b": 3, "status": "active"}]
	if AllianceRules.negotiate_block_reason(0, 2, merge, four) != "merger_barred":
		_fails.append("a merger was refused without naming merger_barred")
	# pairwise mode (#126).
	if AllianceRules.negotiate_block_reason(2, 1, [{"id": "a0", "player_a": 0, "player_b": 1,
			"status": "active"}], four, false) != "pairwise_only":
		_fails.append("pairwise mode refused without naming pairwise_only")
	# total bloc without a shared win (#135).
	var trio := [{"id": "a0", "player_a": 0, "player_b": 1, "status": "active"},
		{"id": "a1", "player_a": 1, "player_b": 2, "status": "active"},
		{"id": "a2", "player_a": 0, "player_b": 2, "status": "active"}]
	if AllianceRules.negotiate_block_reason(3, 2, trio, four, true, false) \
			!= "total_bloc_without_shared_win":
		_fails.append("the total-bloc bar refused without naming total_bloc_without_shared_win")
	# ⚠ ...and an ALLOWED pact returns the empty string, or every check above passes on a function that
	# simply always refuses.
	if AllianceRules.negotiate_block_reason(0, 1, [], four) != "":
		_fails.append("a legal pact was given a rejection reason — the function refuses everything")
	# ⚠ The boolean wrapper must agree with the reasons on every one of these boards.
	for label in ["same_bloc", "bloc_under_notice"]:
		var als: Array = cases[label]
		var allowed: bool = AllianceRules.may_negotiate(0, 1, als, four)
		var reason: String = AllianceRules.negotiate_block_reason(0, 1, als, four)
		if allowed != reason.is_empty():
			_fails.append("may_negotiate and negotiate_block_reason disagree on %s — the log would lie"
				% label)


## ⚠ ToDo #169 / V-08b — a bloc has to be able to REACH the revolt line at all.
##
## V-08 measured a bloc against 1.3x its own parity, and parity is `size / player_count`. With four
## players that puts a trio's line at 97.5 % of ALL power — a share no trio can hold while a fourth
## player is alive. Measured over 100 games: the bloc term is the binding one in 50.2 % of checks, but it
## crosses the line by itself in 2.5 % overall and in **1 of 444** checks at bloc size 3. The loophole
## "allying relieves my own pressure" was closed (the `maxf`); "a galaxy revolts against an over-mighty
## bloc" never existed.
##
## ⚠ And the obvious repair is a trap, which is why it is asserted against below: lowering parity
## sub-linearly puts a PAIR's line at 48.75 % while its fair share is 50 %, so every alliance would be
## under revolt pressure from the day it is signed.
func _check_a_bloc_can_reach_the_revolt_line() -> void:
	# ⚠ The capped rule is NOT the shipped default — it is measured and awaiting a balance decision, so
	# the assertions below drive it through its switch, the same way the #128/#130 ablation checks in
	# alliance_options_test drive theirs. What ships is asserted by the two controls at the end.
	OS.set_environment("WRS_ABLATE", "bloc_revolt_capped")
	var g = MainScript.new()
	g.player_count = 4
	g.game_victory_condition = "dom60"
	g.alliances = [
		{"id": "al_0", "player_a": 0, "player_b": 1, "status": "active"},
		{"id": "al_1", "player_a": 1, "player_b": 2, "status": "active"},
		{"id": "al_2", "player_a": 0, "player_b": 2, "status": "active"}]
	# Trio holding 66 % of all power, evenly split; the fourth player has the rest.
	var powers := {0: 22.0, 1: 22.0, 2: 22.0, 3: 34.0}
	var avg: float = 25.0        # 100 / 4
	var trio: float = _ratio(g, 0, powers, avg)
	if trio < ShipTypes.REBELLION_DOMINANCE_FACTOR:
		_fails.append("a trio holding 66 %% of all power is under the revolt line (%.2f) — with the old rule its "
			% trio + "line sat at 97.5 %%, which no trio can reach while a fourth player lives")

	# ⚠ CONTROL: a PAIR at its fair share must NOT be flagged, or alliances would be suicidal from turn 1.
	var h = MainScript.new()
	h.player_count = 4
	h.game_victory_condition = "dom60"
	h.alliances = [{"id": "al_0", "player_a": 0, "player_b": 1, "status": "active"}]
	var fair := {0: 25.0, 1: 25.0, 2: 25.0, 3: 25.0}
	var pair: float = _ratio(h, 0, fair, 25.0)
	if pair >= ShipTypes.REBELLION_DOMINANCE_FACTOR:
		_fails.append("a pair holding exactly its fair share (50 %% of a four-player map) is already over the "
			+ "revolt line (%.2f) — that is the sub-linear-parity trap, not a fix" % pair)

	# ⚠ CONTROL: an UNALLIED player must be untouched — the rule has to reduce to the pre-FUT-49 formula.
	var k = MainScript.new()
	k.player_count = 4
	k.game_victory_condition = "dom60"
	k.alliances = []
	var solo: float = _ratio(k, 0, {0: 40.0, 1: 20.0, 2: 20.0, 3: 20.0}, 25.0)
	if absf(solo - 1.6) > 0.001:
		_fails.append("an unallied player's pressure is %.3f, expected its plain dominance 1.6 — the bloc branch "
			% solo + "is leaking into the individual case")

	# ⚠ CONTROL: without a share-based victory there is no winning line to cap against, so the rule must
	# fall back to 1.3x parity rather than inventing a number.
	var c = MainScript.new()
	c.player_count = 4
	c.game_victory_condition = "conquest"
	c.alliances = g.alliances.duplicate(true)
	if _ratio(c, 0, powers, avg) >= ShipTypes.REBELLION_DOMINANCE_FACTOR:
		_fails.append("the winning share was used as a cap in a conquest game, where there is none")
	# ⚠ CONTROL: TWO players, one of them alone. `1.3 x 1/2 = 65 %` already exceeds the winning share, so
	# an unguarded cap would move the INDIVIDUAL line from 65 % to 60 % — the rule is about blocs and must
	# not touch the solo case. The four-player control above cannot see this: there the cap never bites on
	# a single player. Found by asking whether a bloc is scored exactly like a lone player.
	var duo = MainScript.new()
	duo.player_count = 2
	duo.game_victory_condition = "dom60"
	duo.alliances = []
	# 62 % of all power: past the capped line (60 %), still under the real one (65 %).
	var duo_r: float = _ratio(duo, 0, {0: 62.0, 1: 38.0}, 50.0)
	if duo_r >= ShipTypes.REBELLION_DOMINANCE_FACTOR:
		_fails.append("a LONE player at 62 %% in a two-player game is over the revolt line (%.2f) — the "
			% duo_r + "bloc cap leaked into the individual rule, whose line is 65 %% there")
	duo.free()

	# ── ToDo #169, the user's shape: the bloc scored as ONE player ──────────────────────────────────
	# Combined power against the ordinary average, NOT divided by the bloc size, minus 5 % per member.
	# One value for the whole bloc, so every member carries it equally.
	OS.set_environment("WRS_ABLATE", "bloc_revolt_allowance")
	# Trio at its own parity: 75 % of a four-player map -> 3.0 x 0.85 = 2.55, far over the line.
	var par := {0: 25.0, 1: 25.0, 2: 25.0, 3: 25.0}
	var one_body: float = _ratio(g, 0, par, 25.0)
	if absf(one_body - 2.55) > 0.01:
		_fails.append("a trio at its own parity scores %.2f, expected 2.55 (3.0 x 0.85) — the bloc is "
			% one_body + "not being measured as ONE player")
	# ⚠ CONTROL: every member carries the SAME value, however small its own share. Riding along in an
	# over-mighty bloc is as dangerous as leading it.
	var lopsided := {0: 5.0, 1: 35.0, 2: 35.0, 3: 25.0}
	if absf(_ratio(g, 0, lopsided, 25.0) - _ratio(g, 1, lopsided, 25.0)) > 0.001:
		_fails.append("the tiny member and the big one carry different bloc pressure — the rule computes "
			+ "ONE value for the whole bloc")
	# ⚠ CONTROL: the maxf survives — allying may never RELIEVE a player's own pressure. A giant allied to
	# two minnows must keep at least its own dominance.
	var giant := {0: 70.0, 1: 5.0, 2: 5.0, 3: 20.0}
	if _ratio(g, 0, giant, 25.0) < 70.0 / 25.0:
		_fails.append("allying LOWERED the giant's pressure below its own dominance — the discount is "
			+ "being applied to the individual term as well")
	# ⚠ CONTROL: an unallied player is untouched by the discount.
	if absf(_ratio(k, 0, {0: 40.0, 1: 20.0, 2: 20.0, 3: 20.0}, 25.0) - 1.6) > 0.001:
		_fails.append("the per-member discount leaked into the solo case")

	OS.set_environment("WRS_ABLATE", "")
	# ⚠ CONTROL on what actually SHIPS: without the switch the trio is back under the line, i.e. V-08 is
	# unchanged. Without this the file would silently start guarding a rule the game does not play.
	if _ratio(g, 0, powers, avg) >= ShipTypes.REBELLION_DOMINANCE_FACTOR:
		_fails.append("the cap is active without its switch — the shipped rule is V-08 until the balance "
			+ "decision is made")
	g.free()
	h.free()
	k.free()
	c.free()
