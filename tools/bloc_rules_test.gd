extends SceneTree

## FUT-49 §8 Stufe 3 — blocs: the shared-win rule and the bloc-aware revolt check.
##
## Two rules that must give the SAME answer to "is a bloc one entity or a set of members" — today they
## disagree, and that disagreement is the loophole: the shared win already sums both partners' production
## while rebellion counts each player alone, so an alliance is a revolt-avoidance tool.
##
## Every case carries its control, because both rules are easy to satisfy vacuously — a victory rule that
## never lets anyone win passes "the passenger does not win", and a revolt check that never fires passes
## "the minnow is not torn apart".
##
## Run:  godot --headless --script res://tools/bloc_rules_test.gd

const MainScript = preload("res://scripts/main.gd")

var _fails: Array[String] = []


func _init() -> void:
	_check_bloc_membership()
	_check_shared_win_needs_every_member_to_pull()
	_check_revolt_sees_the_bloc()
	if _fails.is_empty():
		print("[bloc] RESULT PASS — bloc membership, the pull-your-weight floor, and bloc-aware revolts")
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


## 3b: combined share over the threshold is necessary but NOT sufficient — every member must clear its own
## fair share, or a giant carries passengers over the line.
func _check_shared_win_needs_every_member_to_pull() -> void:
	var g = MainScript.new()
	# Four players, threshold 0.60, fair share 25%.
	# Case 1: 40 % + 25 % = 65 % — over the threshold and both pull their weight.
	if not g._bloc_may_win([0, 1], {0: 40.0, 1: 25.0, 2: 20.0, 3: 15.0}, 100.0, 0.60, 4):
		_fails.append("a bloc where both clear their fair share and the sum is over the threshold cannot win")
	# Case 2: 61 % + 4 % = 65 % — same sum, but p1 is a passenger.
	if g._bloc_may_win([0, 1], {0: 61.0, 1: 4.0, 2: 20.0, 3: 15.0}, 100.0, 0.60, 4):
		_fails.append("a giant carried a passenger over the line — the floor does not bite")
	# Case 3: both pull their weight but the sum is short.
	if g._bloc_may_win([0, 1], {0: 30.0, 1: 28.0, 2: 22.0, 3: 20.0}, 100.0, 0.60, 4):
		_fails.append("a bloc under the combined threshold still won")
	# Case 4: a bloc of three, all above their 25 % floor and over the threshold.
	if not g._bloc_may_win([0, 1, 2], {0: 30.0, 1: 28.0, 2: 26.0, 3: 16.0}, 100.0, 0.60, 4):
		_fails.append("a three-member bloc where everyone pulls their weight cannot win")
	# A single player is not a bloc — the solo path handles that.
	if g._bloc_may_win([0], {0: 90.0}, 100.0, 0.60, 4):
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
