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
	_check_parser_refuses_a_barred_partner()
	_check_rules_explain_what_a_pact_buys()
	_check_grammar_rule_names_are_legal()
	_check_seek_ally_is_binding()
	_check_affirm_is_offered_beside_terminate()
	_check_quiet_turn_offers_no_alliance_action()
	_check_each_gate_event_opens_it()
	_check_a_lasting_lead_does_not_reopen_the_gate()
	if _fails.is_empty():
		print("[alli] RESULT PASS — options match the join rule; each member gets its own negotiation")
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
		"solo win JUST came into reach (dominance crossed)": func(st: Dictionary) -> void:
			st["own_dominance"] = ShipTypes.REBELLION_DOMINANCE_FACTOR + 0.1
			st["new_ai_state"] = {"llm_prev_dominance": ShipTypes.REBELLION_DOMINANCE_FACTOR - 0.2},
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
	# With four players a bloc of three leaves exactly one outsider — and admitting HIM would make the bloc
	# total, which AL-01b forbids. So nobody is offered: p1 and p2 are already inside, p3 is barred by the
	# cap. Both reasons at once, which is why the next check separates them.
	_expect(_partners([
		{"player_a": 0, "player_b": 1, "status": "active", "id": "al_0"},
		{"player_a": 1, "player_b": 2, "status": "active", "id": "al_1"},
	]), [], "a chain of three among four players leaves nobody to approach")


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


## ToDo #106 — the gate must SHUT again once the lead merely persists.
##
## ⚠ This is the assertion the old test lacked, and its absence is why the defect outlived #95: the
## condition was "dominance is high", a STATE, so it held every turn and the option to break the pact
## never left the table. Measured: p1's dominance never fell below 1.41 across 58 mentions. The trigger is
## now the CROSSING, and a lead that simply continues must not re-open anything.
func _check_a_lasting_lead_does_not_reopen_the_gate() -> void:
	var high := ShipTypes.REBELLION_DOMINANCE_FACTOR + 0.5
	# Just crossed -> open. Control: without it the next check could pass on a gate that never opens.
	var st := _state([{"player_a": 0, "player_b": 1, "status": "active", "id": "al_0"}])
	st["own_dominance"] = high
	st["new_ai_state"] = {"llm_prev_dominance": ShipTypes.REBELLION_DOMINANCE_FACTOR - 0.1}
	if LlmPromptBuilder.alliance_action_reason(st, 1).is_empty():
		_fails.append("the gate stayed shut on the turn dominance crossed the threshold")
	# Still high next turn -> SHUT. A lead that persists is not news.
	var st2 := _state([{"player_a": 0, "player_b": 1, "status": "active", "id": "al_0"}])
	st2["own_dominance"] = high + 0.4
	st2["new_ai_state"] = {"llm_prev_dominance": high}
	var still := LlmPromptBuilder.alliance_action_reason(st2, 1)
	if not still.is_empty():
		_fails.append("a lead that merely CONTINUES re-opened the gate — got '%s'; that is a standing "
			% still + "invitation to break the pact, not an event")
	# And a real event must still open it while dominance is unchanged and high.
	var st3 := _state([{"player_a": 0, "player_b": 1, "status": "active", "id": "al_0"}])
	st3["own_dominance"] = high
	st3["new_ai_state"] = {"llm_prev_dominance": high}
	st3["chat"] = [{"sender_id": 1, "recipient_id": 0, "text": "hold", "turn": int(st3["current_turn"])}]
	if LlmPromptBuilder.alliance_action_reason(st3, 1).is_empty():
		_fails.append("a real event (the ally spoke) no longer opens the gate — the fix cut too much")
