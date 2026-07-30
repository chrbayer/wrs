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
	_check_affirm_is_offered_beside_terminate()
	_check_quiet_turn_offers_no_alliance_action()
	_check_each_gate_event_opens_it()
	if _fails.is_empty():
		print("[alli] RESULT PASS — options match the engine's one-alliance-per-player rule")
		quit(0)
		return  # quit() only REQUESTS a quit at end of frame — without this the FAIL block runs too
	for f in _fails:
		print("[alli] FAIL — %s" % f)
	print("[alli] RESULT FAIL")
	quit(1)


## #95: the gate must be SHUT on a quiet turn — that is the whole point. With the actions permanently on
## offer the model filled the slot every round: first breaking 8 of 8 pacts, then affirming on 66% of turns.
func _check_quiet_turn_offers_no_alliance_action() -> void:
	var st := _state([{"player_a": 0, "player_b": 1, "status": "active", "id": "al_0"}])
	var ids: Array = LlmPromptBuilder.diplomacy_id_sets(st)["alliance_ids"]
	if not ids.is_empty():
		_fails.append("quiet turn still offers the alliance actions — got %s" % str(ids))
	if "al_0" in LlmPromptBuilder.diplomacy_options(st):
		_fails.append("quiet turn still names the alliance in the options text")
	# The grammar must not carry the rules either, or the model could still emit them.
	var g := LlmPromptBuilder.stage1_grammar(Ruleset.new(), st)
	if "dterm" in g or "daff" in g:
		_fails.append("quiet turn still has terminate/affirm in the grammar")
	# And the parser must reject them on the non-GBNF path.
	var ctl = load("res://scripts/llm_ai_controller.gd").new()
	var doctrine := '{"posture":"defend","primary_target_owner":-1,"production_stance":"fighters",' \
		+ '"reason":"x","notes":[],"diplomacy":[{"type":"terminate","id":"al_0"}],"speak":false}'
	if not ctl._parse_diplomacy(doctrine, st).is_empty():
		_fails.append("parser accepted terminate on a quiet turn — the gate leaks off the grammar path")
	ctl.free()


## Every gate condition must actually open it, or the AI can never act on a real grievance.
func _check_each_gate_event_opens_it() -> void:
	var cases := {
		"endgame (only two left)": func(st: Dictionary) -> void:
			st["players_info"] = [{"id": 0, "is_eliminated": false}, {"id": 1, "is_eliminated": false},
				{"id": 2, "is_eliminated": true}, {"id": 3, "is_eliminated": true}],
		"solo win in reach (high dominance)": func(st: Dictionary) -> void:
			st["own_dominance"] = ShipTypes.REBELLION_DOMINANCE_FACTOR + 0.1,
		"ally attacked us recently": func(st: Dictionary) -> void:
			st["relations"] = [{"a": 1, "t": 0, "attacks": 2, "systems_taken": 1,
				"betrayals": [], "gifts": 0, "last_turn": int(st["current_turn"])}],
		"ally has broken a pact before": func(st: Dictionary) -> void:
			st["relations"] = [{"a": 1, "t": 0, "attacks": 0, "systems_taken": 0,
				"betrayals": [4], "gifts": 0, "last_turn": 4}],
		"ally spoke to us": func(st: Dictionary) -> void:
			st["chat"] = [{"sender_id": 1, "recipient_id": 0, "text": "hold the line",
				"turn": int(st["current_turn"])}],
	}
	for label in cases:
		var st := _state([{"player_a": 0, "player_b": 1, "status": "active", "id": "al_0"}])
		(cases[label] as Callable).call(st)
		var ids: Array = LlmPromptBuilder.diplomacy_id_sets(st)["alliance_ids"]
		if ids != ["al_0"]:
			_fails.append("gate stayed shut on: %s (got %s)" % [label, str(ids)])
			continue
		if not "UP FOR RECONSIDERATION" in LlmPromptBuilder.diplomacy_options(st):
			_fails.append("gate opened but the options text gives no reason: %s" % label)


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


## #95: while `terminate` was the only legal move an allied player had, the model broke EVERY alliance
## (median lifetime 8 turns -> 1). `affirm` has to reach all three consumers that must not drift apart —
## the options text, the grammar and the parser — or the choice is not really on offer.
func _check_affirm_is_offered_beside_terminate() -> void:
	var st := _state([{"player_a": 0, "player_b": 1, "status": "active", "id": "al_0"}])
	# The gate has to be OPEN for this check — on a quiet turn neither move is on offer, which is what
	# _check_quiet_turn_offers_no_alliance_action verifies. Here the ally just spoke to us.
	st["chat"] = [{"sender_id": 1, "recipient_id": 0, "text": "hold the line", "turn": int(st["current_turn"])}]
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
