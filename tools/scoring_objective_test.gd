extends SceneTree

# FUT-49 §8 Stufe 2 — the OBJECTIVE line states what each outcome is WORTH.
#
# Why it needs a test: this is the one line that tells the model what it is playing for, and it is
# assembled from three switches (victory condition × allied victory on/off × the point constants). A wrong
# combination does not crash and does not look wrong — it just quietly aims the AI at the wrong thing. This
# session already watched a single prompt line flip 4/4 solo wins into 4/4 shared ones.
#
# Drives the real producer (LlmPromptBuilder.world_state), with a control per case: the shared-win scoring
# must be ABSENT when allied victory is off, or "the numbers are present" would pass on a line that always
# prints them.
#
# Run:  godot --headless --script res://tools/scoring_objective_test.gd

var _fails: Array[String] = []


func _init() -> void:
	for vc in ["conquest", "dom60", "dom75"]:
		var on: String = _objective(vc, true)
		var off: String = _objective(vc, false)

		# With a shared win possible, all three values have to be on the table.
		if not "SCORING" in on:
			_fail("%s/allied: no SCORING at all — got: %s" % [vc, on])
			continue
		if not ("scores %d" % ShipTypes.SCORE_SOLO_WIN) in on:
			_fail("%s/allied: the solo value (%d) is missing" % [vc, ShipTypes.SCORE_SOLO_WIN])
		if not ("SHARED win %d" % ShipTypes.SCORE_SHARED_WIN) in on:
			_fail("%s/allied: the shared value (%d) is missing" % [vc, ShipTypes.SCORE_SHARED_WIN])
		# The gap is what makes it a decision rather than a ranking.
		var gap: int = ShipTypes.SCORE_SOLO_WIN - ShipTypes.SCORE_SHARED_WIN
		if not ("costs you %d points" % gap) in on:
			_fail("%s/allied: the cost of settling (%d points) is not stated" % [vc, gap])

		# Control: with no shared win possible, its value must NOT appear — otherwise the model is told
		# about an outcome the rules do not offer.
		if not "SCORING" in off:
			_fail("%s/solo-only: no SCORING at all" % vc)
		if "SHARED win %d" % ShipTypes.SCORE_SHARED_WIN in off:
			_fail("%s/solo-only: still advertises a shared win that cannot happen" % vc)
		if not "NOT possible" in off:
			_fail("%s/solo-only: does not say a shared win is impossible" % vc)

	# The objective must still name the actual win condition — the scoring is an addition, not a swap.
	if not "CONQUEST" in _objective("conquest", true):
		_fail("the conquest condition itself vanished from the objective line")
	if not "60%" in _objective("dom60", true):
		_fail("the dom60 threshold vanished from the objective line")
	if not "75%" in _objective("dom75", true):
		_fail("the dom75 threshold vanished from the objective line")

	if _fails.is_empty():
		print("[score] RESULT PASS — the objective states what each outcome is worth, per victory mode")
		quit(0)
		return
	for f in _fails:
		print("[score] FAIL — %s" % f)
	print("[score] RESULT FAIL")
	quit(1)


## Pull just the OBJECTIVE line out of the real world_state digest.
func _objective(vc: String, allied: bool) -> String:
	var state := {
		"player_id": 0, "current_turn": 5, "victory_condition": vc, "allied_victory": allied,
		"owned_systems": [], "known_systems": [], "my_fleets": [], "alliances": [], "negotiations": [],
		"players_info": [], "contested_ids": [], "ruleset": Ruleset.new(), "new_ai_state": {},
	}
	for line in LlmPromptBuilder.world_state(state).split("\n"):
		if line.begins_with("OBJECTIVE:"):
			return line
	return ""


func _fail(msg: String) -> void:
	_fails.append(msg)
