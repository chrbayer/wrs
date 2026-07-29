extends SceneTree

# #45: an alliance proposal from or to a player who is ALREADY allied is dropped by the engine with a
# silent `return` (main.gd _hotseat_alliance_negotiate, game_session.gd twice). The options the model is
# given must therefore not list those partners — otherwise it proposes into a void every turn, which is
# exactly what happened: 97% of 534 measured proposals died there and nothing ever came back.
#
# The test drives the REAL producer (LlmPromptBuilder.diplomacy_id_sets, which feeds prompt + GBNF +
# parser alike) rather than a hand-written fixture, so it cannot confirm my own assumption about the
# data shape. Run: godot --headless --script res://tools/alliance_options_test.gd

var _fails: Array[String] = []


func _init() -> void:
	_check_free_field_offers_everyone()
	_check_allied_proposer_gets_nobody()
	_check_allied_candidate_is_hidden()
	_check_notice_period_still_blocks()
	if _fails.is_empty():
		print("[alli] RESULT PASS — options match the engine's one-alliance-per-player rule")
		quit(0)
		return  # quit() only REQUESTS a quit at end of frame — without this the FAIL block runs too
	for f in _fails:
		print("[alli] FAIL — %s" % f)
	print("[alli] RESULT FAIL")
	quit(1)


func _state(alliances: Array) -> Dictionary:
	# Turn 9 and a scouted rival clear the opening gate (alliance_proposals_allowed).
	var infos: Array = []
	for i in range(4):
		infos.append({"id": i, "is_eliminated": false})
	return {
		"player_id": 0, "current_turn": 9, "ruleset": Ruleset.new(),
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


func _check_allied_proposer_gets_nobody() -> void:
	# p0 is allied to p1 → p0 may not propose to ANYONE (this is the 78% case).
	_expect(_partners([{"player_a": 0, "player_b": 1, "status": "active", "id": "al_0"}]), [],
		"proposer already allied")


func _check_allied_candidate_is_hidden() -> void:
	# p0 is free, but p2 and p3 are allied to each other → only p1 remains (the 18% case).
	_expect(_partners([{"player_a": 2, "player_b": 3, "status": "active", "id": "al_0"}]), [1],
		"candidate already allied")


func _check_notice_period_still_blocks() -> void:
	# The engine blocks on `status != "dissolved"`, so an alliance under notice blocks too — while a
	# dissolved one frees both sides again. Mirroring "active" instead would re-open a smaller gap.
	_expect(_partners([{"player_a": 0, "player_b": 1, "status": "terminating", "id": "al_0"}]), [],
		"own alliance under notice")
	_expect(_partners([{"player_a": 0, "player_b": 1, "status": "dissolved", "id": "al_0"}]), [1, 2, 3],
		"dissolved alliance frees both sides")
