extends SceneTree

## FUT-49 §3 / Stufe 4 — THE PACT'S TERM (AL-94).
##
## Until now the only way out of an alliance was to TERMINATE it, which made the breach the normal exit:
## it carried no stigma and cost nothing, and `notice_rounds` — a term that has been in the data model,
## the UI and AL-23a since FUT-29 — priced an act everybody performed anyway. A pact with an end date
## turns that round: the ordinary ending is the EXPIRY, and terminating becomes the deliberate breach the
## notice period was always meant to price.
##
## What this test pins down, and why each half is a separate assertion rather than one happy path:
##
##   1. A pact reaches its date and dissolves WITHOUT notice, WITHOUT a `terminated_by`, and WITHOUT the
##      AL-63 cooldown. Each of those three absences is a decision: nobody gave notice, so AL-23b's
##      vision asymmetry must not arise; nobody breached, so the pair may renew at once.
##   2. An unlimited pact (`expires_turn` = -1) never expires — that is every pact written before this
##      stage and every old savegame, and they have to keep meaning what they meant.
##   3. A notice period cannot carry a pact PAST its own date: whichever comes first ends it.
##   4. The date belongs to the BLOC. A newcomer takes over the sitting members' date instead of
##      restarting the clock, or the clique would come apart pairwise — members allied for victory while
##      `_are_allied` is false between them, which is the inconsistency Stufe 3′ exists to prevent.
##
## Run:  godot --headless --script res://tools/pact_term_test.gd

const MainScript = preload("res://scripts/main.gd")

var _fails: Array[String] = []


func _init() -> void:
	_test_expiry_dissolves()
	_test_unlimited_never_expires()
	_test_notice_cannot_outlast_the_term()
	_test_bloc_shares_one_date()
	_test_admission_takes_over_the_date()
	_test_terms_carry_the_number()
	_test_contract_is_counter_priced()
	_test_heuristic_states_its_terms()
	_test_counter_offer()
	_test_grammar_and_parser()
	_test_options_state_the_numbers()
	_test_position_stands_at_the_option()

	var ok := _fails.is_empty()
	print("[term] RESULT %s — a pact ends at its date, without notice, cooldown or a terminator%s" % [
		"PASS" if ok else "FAIL", "" if ok else " (%d check(s) failed)" % _fails.size()])
	quit(0 if ok else 1)


func _game(turn: int = 10):
	var m = MainScript.new()
	m.current_turn = turn
	m.player_count = 4
	m.players.clear()
	for i in range(4):
		m.players.append(Player.new(i, "p%d" % i, true))
	m.alliances = []
	m.alliance_negotiations = []
	m._game_logger = load("res://scripts/game_logger.gd").new()
	return m


func _pact(id: String, a: int, b: int, expires: int, formed: int = 1, notice: int = 5) -> Dictionary:
	return {"id": id, "player_a": a, "player_b": b, "status": "active", "formed_turn": formed,
		"notice_rounds": notice, "expires_turn": expires,
		"terminated_by": -1, "termination_turn": -1}


## 1 — the date arrives and the pact is simply over, for both sides at once.
func _test_expiry_dissolves() -> void:
	var m = _game(19)
	m.alliances = [_pact("al_0", 0, 1, 20)]

	# One turn before: still standing. Without this the test would pass on a rule that expires
	# everything unconditionally.
	m._hotseat_process_alliance_terminations()
	if str(m.alliances[0]["status"]) != "active":
		_fail("a pact expired a turn EARLY (turn 19, date 20)")

	m.current_turn = 20
	m._hotseat_process_alliance_terminations()
	if str(m.alliances[0]["status"]) != "dissolved":
		_fail("a pact that reached its date is still %s" % m.alliances[0]["status"])
	# ⚠ The three absences. A terminator would hand one side AL-23b's free reconnaissance window, and a
	# cooldown would punish a pair that did exactly what it agreed to do.
	if int(m.alliances[0].get("terminated_by", -1)) != -1:
		_fail("an EXPIRED pact records a terminator (%d) — nobody broke it"
			% int(m.alliances[0]["terminated_by"]))
	for pid in [0, 1]:
		var cd: Dictionary = m.players[pid].ai_state.get("alliance_cooldowns", {})
		if not cd.is_empty():
			_fail("expiry wrote an AL-63 cooldown for p%d (%s) — letting a pact run out is no breach"
				% [pid, cd])
	if m._are_allied(0, 1):
		_fail("an expired pact still binds")
	m.free()


## 2 — everything written before this stage is unlimited and stays that way.
func _test_unlimited_never_expires() -> void:
	var m = _game(400)
	m.alliances = [_pact("al_0", 0, 1, -1)]
	m._hotseat_process_alliance_terminations()
	if str(m.alliances[0]["status"]) != "active":
		_fail("a pact WITHOUT a date (an old savegame) expired at turn 400")
	# The same via the field being absent altogether, which is what a save from before Stufe 4 holds.
	var legacy: Dictionary = _pact("al_1", 2, 3, -1)
	legacy.erase("expires_turn")
	if AllianceRules.pact_expired(legacy, 999):
		_fail("a pact with no expires_turn field at all was treated as expired")
	m.free()


## 3 — a notice period is a delay on LEAVING, never an extension of the pact.
func _test_notice_cannot_outlast_the_term() -> void:
	var m = _game(12)
	# p0 gave notice at turn 11 with a 20-turn notice; the pact's own date is 14.
	var al: Dictionary = _pact("al_0", 0, 1, 14, 1, 20)
	al["status"] = "terminating"
	al["terminated_by"] = 0
	al["termination_turn"] = 11
	m.alliances = [al]
	m._hotseat_process_alliance_terminations()
	if str(m.alliances[0]["status"]) != "terminating":
		_fail("a terminating pact died before EITHER date")
	m.current_turn = 14
	m._hotseat_process_alliance_terminations()
	if str(m.alliances[0]["status"]) != "dissolved":
		_fail("a notice period carried a pact past its own expiry date (notice would run to turn 31)")
	m.free()


## 4a — every pact of a bloc carries the same date, so the bloc ends whole.
func _test_bloc_shares_one_date() -> void:
	var m = _game(30)
	m.alliances = [_pact("al_0", 0, 1, 30), _pact("al_1", 0, 2, 30), _pact("al_2", 1, 2, 30)]
	m._hotseat_process_alliance_terminations()
	for al in m.alliances:
		if str(al["status"]) != "dissolved":
			_fail("bloc pact %s survived the shared date" % al["id"])
	m.free()


## 4b — and an admission takes that date over instead of starting its own clock.
func _test_admission_takes_over_the_date() -> void:
	var alliances: Array = [_pact("al_0", 0, 1, 25)]
	# p2 applies at turn 20 asking for a 40-turn term: it gets the bloc's date, not turn 60.
	var got: int = AllianceRules.admission_expiry(2, 0, alliances, 20, 40)
	if got != 25:
		_fail("a newcomer set its own date: got %d, the bloc runs to 25" % got)
	if AllianceRules.bloc_expiry(0, alliances) != 25:
		_fail("bloc_expiry did not report the sitting members' date")

	# Control: between two players with NO pact the proposed duration applies, counted from now — or
	# the rule above would pass simply because everything is forced to one value.
	var free_pair: int = AllianceRules.admission_expiry(2, 3, [], 20, 8)
	if free_pair != 28:
		_fail("two unallied players could not set their own term: got %d, expected 28" % free_pair)
	# Control: term 0 still means unlimited, which is what an offer without the field carries.
	if AllianceRules.admission_expiry(2, 3, [], 20, 0) != -1:
		_fail("term 0 stopped meaning 'unlimited'")

	# Two BLOCS merging keep the EARLIER date: a later one would bind a member past what it agreed to.
	var two_blocs: Array = [_pact("al_0", 0, 1, 25), _pact("al_1", 2, 3, 40)]
	if AllianceRules.admission_expiry(1, 2, two_blocs, 20, 50) != 25:
		_fail("merging two blocs did not take the earlier date")
	# And a real formation writes it: p2 joining {0,1} must land on the same date as they hold.
	var m = _game(20)
	m.alliances = [_pact("al_0", 0, 1, 25)]
	var joined: int = AllianceRules.admission_expiry(2, 1, m.alliances, m.current_turn,
		ShipTypes.ALLIANCE_TERM_LONG)
	m.alliances.append(_pact("al_1", 2, 1, joined, 20))
	var second: int = AllianceRules.admission_expiry(2, 0, m.alliances, m.current_turn,
		ShipTypes.ALLIANCE_TERM_LONG)
	if joined != 25 or second != 25:
		_fail("the pairs of one admission got different dates (%d / %d) — the clique would come apart"
			% [joined, second])
	m.free()


## The negotiated DURATION has to survive the trip through a proposal and turn into a date at formation.
## ⚠ This is the half a hand-written term literal would have dropped silently: main.gd built the offer,
## the flip and the blank by typing the keys out, so a forgotten `term_rounds` would have produced a
## perfectly valid pact with no date at all.
func _test_terms_carry_the_number() -> void:
	var m = _game(5)
	m.current_player = 0
	m._hotseat_alliance_negotiate(1, AllianceRules.make_terms(
		ShipTypes.ALLIANCE_NOTICE_SHORT, ShipTypes.ALLIANCE_TERM_SHORT, 0, 0, 0, 0))
	if m.alliance_negotiations.is_empty():
		_fail("the proposal was refused outright")
		m.free()
		return
	var t: Dictionary = m.alliance_negotiations[0]["terms"]
	if int(t.get("term_rounds", -1)) != ShipTypes.ALLIANCE_TERM_SHORT:
		_fail("the offer lost its term: %s" % t)
	if int(t.get("notice_rounds", -1)) != ShipTypes.ALLIANCE_NOTICE_SHORT:
		_fail("the offer lost its notice period: %s" % t)

	# Flipping the offer for the other side must move the PAYMENTS and leave the two contract numbers
	# alone — they bind both parties and have no direction.
	var flipped: Dictionary = AllianceRules.flip_terms(
		AllianceRules.make_terms(3, 9, 1, 2, 3, 4))
	if int(flipped["term_rounds"]) != 9 or int(flipped["notice_rounds"]) != 3:
		_fail("flipping an offer changed a contract number: %s" % flipped)
	if int(flipped["pay_a_fighters"]) != 3 or int(flipped["pay_b_fighters"]) != 1:
		_fail("flipping an offer did not swap the payments: %s" % flipped)
	# Out-of-range values are clamped, not honoured — an LLM field and a wire message both land here.
	if AllianceRules.clamp_term(999) != ShipTypes.ALLIANCE_TERM_MAX \
			or AllianceRules.clamp_term(1) != ShipTypes.ALLIANCE_TERM_MIN \
			or AllianceRules.clamp_term(0) != 0:
		_fail("clamp_term let an out-of-range term through")
	m.free()


## AL-95 — the two numbers must point in OPPOSITE directions depending on where the player stands, or
## §3's claim that this is the first genuinely counter-priced axis is empty. Both numbers move together
## (long pact, long notice for the weak side) because both express the same wish: to be tied in.
func _test_contract_is_counter_priced() -> void:
	var weak: Dictionary = AllianceRules.proposed_contract(2, 6)   # they hold 3× my systems
	if int(weak["term_rounds"]) != ShipTypes.ALLIANCE_TERM_LONG \
			or int(weak["notice_rounds"]) != ShipTypes.ALLIANCE_NOTICE_LONG:
		_fail("the WEAKER side did not ask to be tied in: %s" % weak)
	var strong: Dictionary = AllianceRules.proposed_contract(6, 2)
	if int(strong["term_rounds"]) != ShipTypes.ALLIANCE_TERM_SHORT \
			or int(strong["notice_rounds"]) != ShipTypes.ALLIANCE_NOTICE_SHORT:
		_fail("the STRONGER side did not ask to keep its hands free: %s" % strong)
	# The middle is the reachable rest position — and it is what an equal board must produce, or the rule
	# would be a coin toss dressed up as a preference.
	var even: Dictionary = AllianceRules.proposed_contract(5, 5)
	if int(even["term_rounds"]) != ShipTypes.ALLIANCE_TERM_MID \
			or int(even["notice_rounds"]) != ShipTypes.ALLIANCE_NOTICE_MID:
		_fail("an even board did not produce the middle rung: %s" % even)
	# A player who can see nothing of the other side must not read that as "they are tiny".
	if int(AllianceRules.proposed_contract(4, 0)["term_rounds"]) != ShipTypes.ALLIANCE_TERM_MID:
		_fail("an unscouted partner was treated as a weak one")


## And the heuristic has to actually SEND them — the action carried no contract at all before, so the
## apply path filled in a constant for both branches.
func _test_heuristic_states_its_terms() -> void:
	# ⚠ The STRONG side, and that is not an arbitrary pick — it is the only side the heuristic can be
	# when it proposes. AL-84's entry floor refuses a partner that is both `lead_bar` times bigger AND two
	# systems ahead, which is a strictly wider net than this rule's 1.6× bar: every board on which the
	# heuristic would want the LONG rung is a board on which its own entry rule already refuses the pact.
	# So the LONG branch is live for the heuristic only when ACCEPTING (see the directional control
	# below) and for the LLM, whose `TRAP-outgrown` is a verdict the persona weighs rather than a bar.
	# Asserting it on the proposal path would have been a test of a rule that cannot fire.
	var st: Dictionary = _diplo_state(6, [1, -1, -1])
	var acts: Array = AiController._compute_diplomacy_actions(st, Player.AiTactic.BALANCED)
	var neg: Dictionary = {}
	for a in acts:
		if str(a.get("type", "")) == "negotiate":
			neg = a
	if neg.is_empty():
		_fail("the heuristic proposed nothing on a board built to make it want a pact")
	else:
		if int(neg.get("term_rounds", -1)) != ShipTypes.ALLIANCE_TERM_SHORT:
			_fail("the strong side's proposal carries term %s, not the SHORT rung"
				% neg.get("term_rounds", "<missing>"))
		if int(neg.get("notice_rounds", -1)) != ShipTypes.ALLIANCE_NOTICE_SHORT:
			_fail("the strong side's proposal carries notice %s, not the SHORT rung"
				% neg.get("notice_rounds", "<missing>"))

	# Coherence with the acceptance side (AL-76's rule, one term further in): a player whose own rule says
	# SHORT must not sign a long pact — and the control is that the same offer to a WEAK player stands.
	var strong: Dictionary = _diplo_state(6, [1, -1, -1])
	var long_offer: Dictionary = {"player_a": 1, "player_b": 0, "negotiation_id": "neg_0",
		"approved_by": [1], "last_modified_by": 1,
		"terms": AllianceRules.make_terms(ShipTypes.ALLIANCE_NOTICE_LONG,
			ShipTypes.ALLIANCE_TERM_LONG, 0, 0, 0, 0)}
	if AiController._offer_refusal_reason(strong, Player.AiTactic.BALANCED, 1, long_offer) != "term_too_long":
		_fail("a player that would itself ask for a SHORT pact accepted a 40-turn one: %s"
			% AiController._offer_refusal_reason(strong, Player.AiTactic.BALANCED, 1, long_offer))
	var weak_side: Dictionary = _diplo_state(2, [1, 1, 1, 1, 1, 1])
	if AiController._offer_refusal_reason(weak_side, Player.AiTactic.BALANCED, 1, long_offer) == "term_too_long":
		_fail("the WEAK side refused the long pact it wants itself — the rule is not directional")
	# ⚠ The MIDDLE rung must NOT trip it, and that is the calibration the measurement forced. The first
	# version refused anything longer than what it would have asked for, which is what a partner reading
	# the board as even proposes — 2493 refusals over 1600 games and shared wins 297 -> 251
	# (`docs/sim-runs/pact-term-174`). Refusing the middle is not §3's conflict; being asked to be tied in
	# for the LONG term while holding the board is.
	var mid_offer: Dictionary = long_offer.duplicate()
	mid_offer["terms"] = AllianceRules.make_terms(ShipTypes.ALLIANCE_NOTICE_MID,
		ShipTypes.ALLIANCE_TERM_MID, 0, 0, 0, 0)
	if AiController._offer_refusal_reason(strong, Player.AiTactic.BALANCED, 1, mid_offer) == "term_too_long":
		_fail("the MIDDLE term was refused as too long — the rule is back to its strict reading")
	# And a SHORT offer must never trip it, whichever side asks.
	var short_offer: Dictionary = long_offer.duplicate()
	short_offer["terms"] = AllianceRules.make_terms(ShipTypes.ALLIANCE_NOTICE_SHORT,
		ShipTypes.ALLIANCE_TERM_SHORT, 0, 0, 0, 0)
	if AiController._offer_refusal_reason(strong, Player.AiTactic.BALANCED, 1, short_offer) == "term_too_long":
		_fail("a SHORT pact was refused as too long")


## ToDo #178 / AL-100 — auf ein zu langes Angebot GEGENBIETEN statt abbrechen.
##
## ⚠ Was hier bewacht wird, ist der Unterschied zwischen Verhandeln und Ausfuellen. Bis AL-100 kannte
## die Heuristik auf ein Angebot nur `approve` und `cancel`; gemessen waren 585 Updates auf 24 982
## Verhandlungen (2,3 %). Ein Handel braucht einen Rueckweg.
func _test_counter_offer() -> void:
	var strong: Dictionary = _diplo_state(6, [1, -1, -1])
	var long_offer: Dictionary = {"player_a": 1, "player_b": 0, "negotiation_id": "neg_c1",
		"approved_by": [], "last_modified_by": 1,
		"terms": AllianceRules.make_terms(ShipTypes.ALLIANCE_NOTICE_LONG,
			ShipTypes.ALLIANCE_TERM_LONG, 0, 0, 0, 0)}
	strong["negotiations"] = [long_offer]

	var acts: Array = AiController._compute_diplomacy_actions(strong, Player.AiTactic.BALANCED)
	var counter: Dictionary = {}
	for a in acts:
		if str(a.get("type", "")) == "negotiate" and int(a.get("partner_id", -1)) == 1:
			counter = a
	if counter.is_empty():
		var kinds: Array = []
		for a in acts:
			kinds.append(str(a.get("type", "")))
		_fail("kein Gegenangebot auf ein zu langes Angebot — stattdessen: %s" % str(kinds))
		return
	# ⚠ Die Zahl muss die EIGENE sein, sonst ist es kein Gegenangebot, sondern ein Echo.
	if int(counter.get("term_rounds", -1)) != ShipTypes.ALLIANCE_TERM_SHORT:
		_fail("das Gegenangebot traegt term %s statt der eigenen SHORT-Stufe"
			% counter.get("term_rounds", "<fehlt>"))
	for a in acts:
		if str(a.get("type", "")) == "cancel" and str(a.get("negotiation_id", "")) == "neg_c1":
			_fail("neben dem Gegenangebot wurde dieselbe Verhandlung auch abgebrochen")

	# ⚠ GRENZE: hoechstens EIN Gegenangebot je Seite und Verhandlung — sonst ueberbieten sich zwei
	# Heuristiken bis zum Ablauf (#143s Ping-Pong, 290 Zustimmungen und NULL Buendnisse).
	var again: Dictionary = _diplo_state(6, [1, -1, -1])
	again["negotiations"] = [long_offer]
	again["new_ai_state"]["countered_negs"] = {"neg_c1": 30}
	var acts2: Array = AiController._compute_diplomacy_actions(again, Player.AiTactic.BALANCED)
	var second := false
	var cancelled := false
	for a in acts2:
		if str(a.get("type", "")) == "negotiate" and int(a.get("partner_id", -1)) == 1: second = true
		if str(a.get("type", "")) == "cancel" and str(a.get("negotiation_id", "")) == "neg_c1": cancelled = true
	if second:
		_fail("zweites Gegenangebot in derselben Verhandlung — die Grenze greift nicht")
	if not cancelled:
		_fail("nach dem Gegenangebot wurde weder abgebrochen noch zugestimmt — die Verhandlung haengt")

	# ⚠ Und der Merker muss die Runde ueberleben. Wird er nicht mitgetragen, ist die Grenze wirkungslos —
	# genau die Bauform, mit der AL-63 sein ganzes Leben lang nichts tat (#105).
	var carried: Dictionary = AiController._build_state(0, Player.AiTactic.BALANCED, [], [], {}, [], [],
		[], {"countered_negs": {"neg_c1": 30}}, [], 31, [], [], [])
	if not (carried.get("new_ai_state", {}).get("countered_negs", {}) as Dictionary).has("neg_c1"):
		_fail("`countered_negs` ueberlebt die Rundengrenze nicht — die Grenze waere wirkungslos")


## AL-96 — grammar, prompt and parser have to agree, because that trio is where this project's most
## repeated defect lives: #45 (engine refused, prompt kept offering), #109 (parser validated against
## nothing), #115 (the fact was stated where nobody reads it).
func _test_grammar_and_parser() -> void:
	var g: String = LlmPromptBuilder.stage1_grammar(Ruleset.new(), {})
	if not g.contains("pact    ::="):
		_fail("the grammar has no rule for the contract numbers")
	for v in [ShipTypes.ALLIANCE_TERM_SHORT, ShipTypes.ALLIANCE_TERM_MID, ShipTypes.ALLIANCE_TERM_LONG]:
		if not g.contains('"%d"' % v):
			_fail("the grammar does not offer the term rung %d — prompt and grammar have drifted" % v)
	# ⚠ llama.cpp accepts only [a-zA-Z0-9-] in a rule NAME; one underscore silently invalidates the whole
	# grammar and every turn falls back to the heuristic without looking like a grammar problem.
	var re := RegEx.new()
	re.compile("(?m)^([A-Za-z0-9_-]+)\\s+::=")
	for m in re.search_all(g):
		if m.get_string(1).contains("_"):
			_fail("GBNF rule name '%s' contains an underscore — llama.cpp rejects the WHOLE grammar"
				% m.get_string(1))

	# ToDo #183 — the legal ids must be IN the grammar, not only in the prompt. `from`/`to`/`system` used
	# to be a free `int`; the options block names systems as `S6` while the schema wants a bare 6, and
	# gemma-4-31B answered `-1` at every one of them — 12 of 12 proposals dropped, no move at all.
	#
	# ⚠ The dangerous half is the EMPTY set: `tgtid ::=` with no alternatives is invalid GBNF, which
	# invalidates the WHOLE grammar and drops every turn into the heuristic without looking like a
	# grammar problem. So both cases are asserted: ids present, and nothing attackable.
	var g_ids: String = LlmPromptBuilder.stage2_grammar(Ruleset.new(), _grammar_state(7, [3, 9]))
	if not g_ids.contains("srcid   ::= \"7\""):
		_fail("stage2 grammar does not carry the owned system id as a source alternative")
	if not g_ids.contains("tgtid"):
		_fail("stage2 grammar does not carry the attackable ids as a target alternative")
	if g_ids.contains("ws int ws \",\" ws \"\\\"to\\\"\""):
		_fail("stage2 grammar still uses a free int for a fleet source")
	for line in g_ids.split("\n"):
		var t: String = line.strip_edges()
		if t.begins_with("srcid") or t.begins_with("tgtid"):
			if t.split("::=")[1].strip_edges().is_empty():
				_fail("EMPTY alternative in `%s` — that is invalid GBNF and kills the whole grammar" % t)

	var g_none: String = LlmPromptBuilder.stage2_grammar(Ruleset.new(), _grammar_state(7, []))
	if not g_none.contains("attacks ::= \"[]\""):
		_fail("with nothing attackable the attacks list must be pinned to [] instead of an empty rule")
	if g_none.contains("tgtid   ::= \n") or g_none.contains("tgtid   ::= "):
		_fail("with nothing attackable the grammar must not define an empty `tgtid`")

	# ⚠ A whitespace rule must be BOUNDED. `ws ::= [ \t\n]*` is unbounded and `ws` sits at every seam of
	# the grammar, so at any one of them the model may emit whitespace for ever — only the token limit
	# ends the turn. llama and qwen emit EOS on their own and never fell in; gemma-4-31B fell in every
	# turn: 18 465 characters of answer, 99.2 % whitespace, 615 s for ONE turn against 3-9 s. The
	# 56 925-character outlier in the llama stage-2 run (#181) was the same crack.
	#
	# ⚠ Guarding "the ROOT rule must not end in ws" is NOT enough, and it looked like a fix: the first
	# decision after it was fast, and the next whitespace block simply sat one seam further in, behind
	# `},` inside the attacks array. The bound belongs on the RULE, so that is what is checked here.
	for pair in [["stage1", LlmPromptBuilder.stage1_grammar(Ruleset.new(), {})],
			["stage2", LlmPromptBuilder.stage2_grammar(Ruleset.new())],
			["single", LlmPromptBuilder.single_call_grammar(Ruleset.new(), {})]]:
		var saw_ws := false
		for line in str(pair[1]).split("\n"):
			var t: String = line.strip_edges()
			if not t.begins_with("ws"):
				continue
			saw_ws = true
			if t.ends_with("*") or t.ends_with("+"):
				_fail("%s grammar: `%s` is unbounded — the model may emit whitespace until the "
					% [pair[0], t] + "token limit at every seam")
		if not saw_ws:
			_fail("%s grammar defines no `ws` rule — this check would pass vacuously" % pair[0])

	# ⚠ The ablation has to remove the paragraph AND the grammar fields TOGETHER. Half an ablation is
	# worse than none: the arm would believe it is measuring a world without the term while the model
	# could still emit one, and the comparison would silently be between two versions of the same thing.
	OS.set_environment("WRS_ABLATE", "pact_terms")
	var g_off: String = LlmPromptBuilder.stage1_grammar(Ruleset.new(), _diplo_state(4, [1, -1, -1]))
	var p_off: String = LlmPromptBuilder.system_prompt("warlord", Ruleset.new())
	OS.set_environment("WRS_ABLATE", "")
	if g_off.contains('( ws "," ws pact )?'):
		_fail("WRS_ABLATE=pact_terms left the contract fields in the negotiate grammar rule")
	if p_off.contains("THE TWO CONTRACT NUMBERS"):
		_fail("WRS_ABLATE=pact_terms left the contract paragraph in the prompt")
	# Positive control: without the switch BOTH are there, or the assertions above pass on a bug.
	if not LlmPromptBuilder.system_prompt("warlord", Ruleset.new()).contains("THE TWO CONTRACT NUMBERS"):
		_fail("the contract paragraph is missing from the prompt even WITHOUT the ablation")

	# ⚠ ToDo #180 — JEDE REFERENZIERTE REGEL MUSS DEFINIERT SEIN, in jedem Zweig.
	#
	# Eine unaufgeloeste Regel macht die GANZE GBNF ungueltig, und der Ausfall sieht nicht nach einem
	# Grammatikproblem aus: jeder Zug faellt still in die Heuristik zurueck. Dieselbe Klasse wie der
	# Unterstrich im Regelnamen zwei Zeilen weiter oben — und beim Bau von #180 ist es prompt passiert,
	# weil `diplons` unbedingt angehaengt wurde und `dactns` nur manchmal entstand.
	for st in [{}, _diplo_state(4, [1, 1, 1]), _diplo_state(1, [])]:
		var gg: String = LlmPromptBuilder.stage1_grammar(Ruleset.new(), st)
		var defined := {}
		for l in gg.split("\n"):
			var t := l.strip_edges()
			var at := t.find("::=")
			if at > 0:
				defined[t.substr(0, at).strip_edges()] = true
		for l2 in gg.split("\n"):
			var at2 := l2.find("::=")
			if at2 < 0:
				continue
			# Zeichenketten-Literale entfernen, sonst zaehlen Wortinhalte wie "expand" als Regelverweis.
			# ⚠ Zeichenketten UND Zeichenklassen ueberspringen. Ohne die Klassen meldet der Waechter `t`
			# und `n` aus `ws ::= [ \\t\\n]*` als fehlende Regeln — ein Waechter, der falsch alarmiert,
			# wird abgeschaltet und schuetzt dann gar nichts mehr.
			var rhs := ""
			var inq := false
			var incls := false
			var body2 := l2.substr(at2 + 3)
			for ci in range(body2.length()):
				var ch := body2[ci]
				var esc: bool = ci > 0 and body2[ci - 1] == "\\"
				if ch == "\"" and not esc and not incls:
					inq = not inq
				elif ch == "[" and not esc and not inq:
					incls = true
				elif ch == "]" and not esc and not inq:
					incls = false
				elif not inq and not incls:
					rhs += ch
			var wre := RegEx.new()
			wre.compile("[a-z][a-z0-9-]*")
			for m3 in wre.search_all(rhs):
				var name := m3.get_string(0)
				if name in ["ws", "int", "string"] or defined.has(name):
					continue
				_fail("GBNF: Regel '%s' wird benutzt, ist aber nicht definiert — die GANZE Grammatik ist "
					% name + "damit ungueltig und jeder Zug faellt still zurueck")

	# ⚠ ToDo #180 — DIE EIGENTLICHE ZUSICHERUNG: wer "ich suche keinen Verbuendeten" antwortet, kann
	# anschliessend gar keinen Vorschlag mehr ausdruecken.
	#
	# #112 machte `seek_ally` bindend — der Parser setzt bei false `allow_new = false` und verwirft jeden
	# `negotiate`. Gemessen ueber Partien und `docs/sim-runs/decision-ab-181`: das Modell tat beides im
	# selben Objekt, rund 27 % aller Vorschlaege starben so lautlos. Das ist die #45-Form. Die Bindung
	# bleibt richtig; die Grammatik darf den Widerspruch nur nicht mehr zulassen (wie LM-41 es fuer die
	# Typ/Id-Paarung tut).
	var gsplit: String = LlmPromptBuilder.stage1_grammar(Ruleset.new(), _offer_state())
	var brline := ""
	var yesline := ""
	for l3 in gsplit.split("\n"):
		if l3.begins_with("allyno"):
			brline = l3
		elif l3.begins_with("allyyes"):
			yesline = l3
	if brline.is_empty() or yesline.is_empty():
		_fail("die Wurzel verzweigt nicht auf seek_ally — #180 ist nicht wirksam:\n%s" % gsplit)
	else:
		if not brline.contains("diplons"):
			_fail("der false-Zweig benutzt nicht die negotiate-freie Liste: %s" % brline)
		if not yesline.contains("diplo") or yesline.contains("diplons"):
			_fail("der true-Zweig benutzt nicht die VOLLE Liste: %s" % yesline)
	# ...und die negotiate-freie Liste darf `dneg` nirgends erreichen.
	var nsrule := ""
	for l4 in gsplit.split("\n"):
		if l4.begins_with("dactns"):
			nsrule = l4
	if nsrule.contains("dneg"):
		_fail("die negotiate-freie Aktionsliste enthaelt doch `dneg`: %s" % nsrule)
	# Positivkontrolle: der VOLLE Zweig muss `dneg` anbieten, sonst prueft das obige nichts.
	var full := ""
	for l5 in gsplit.split("\n"):
		if l5.begins_with("dact "):
			full = l5
	if not full.contains("dneg"):
		_fail("die volle Aktionsliste bietet kein `dneg` an — die Kontrolle ist wertlos: %s" % full)

	var llm = load("res://scripts/llm_ai_controller.gd").new()
	var stated: Array = llm._parse_diplomacy(
		'{"diplomacy": [{"type": "negotiate", "id": "2", "why": "x", "term": %d, "notice": %d}]}'
		% [ShipTypes.ALLIANCE_TERM_LONG, ShipTypes.ALLIANCE_NOTICE_LONG])
	if stated.size() != 1:
		_fail("the parser dropped a negotiate action carrying contract numbers")
	elif int(stated[0].get("term_rounds", -1)) != ShipTypes.ALLIANCE_TERM_LONG \
			or int(stated[0].get("notice_rounds", -1)) != ShipTypes.ALLIANCE_NOTICE_LONG:
		_fail("the parser lost the contract numbers: %s" % stated[0])
	# Omitted = the default, which is the rest position the model must be able to reach without choosing.
	var bare: Array = llm._parse_diplomacy('{"diplomacy": [{"type": "negotiate", "id": "2", "why": "x"}]}')
	if bare.size() != 1 or int(bare[0].get("term_rounds", -1)) != ShipTypes.ALLIANCE_TERM_DEFAULT:
		_fail("an offer without a term field did not fall back to the default: %s" % bare)
	# A value the grammar cannot produce still has to be survivable — the non-GBNF paths exist.
	var wild: Array = llm._parse_diplomacy(
		'{"diplomacy": [{"type": "negotiate", "id": "2", "why": "x", "term": 9999, "notice": 0}]}')
	if wild.size() != 1 or int(wild[0].get("term_rounds", -1)) != ShipTypes.ALLIANCE_TERM_MAX \
			or int(wild[0].get("notice_rounds", -1)) < 1:
		_fail("an out-of-range contract number was not clamped: %s" % wild)
	llm.free()


## And the numbers have to stand AT THE OPTION. #115 measured what a fact is worth elsewhere: 0 citations
## in 392 decisions from the stock digest, 5.1 % once the same fact moved onto the option.
func _test_options_state_the_numbers() -> void:
	var st: Dictionary = _diplo_state(4, [1, -1, -1])
	st["current_turn"] = 12
	st["alliances"] = [_pact("al_0", 0, 1, 20, 5, 5)]
	var stakes: String = LlmPromptBuilder.alliance_stakes(st, st["alliances"][0], 1)
	if not stakes.contains("ENDS BY ITSELF in 8t"):
		_fail("the ALLY option does not say when the pact ends by itself: %s" % stakes)
	# Control: an unlimited pact must say nothing, or the line becomes the wallpaper #123 removed.
	var st2: Dictionary = st.duplicate()
	st2["alliances"] = [_pact("al_1", 0, 1, -1, 5, 5)]
	if LlmPromptBuilder.alliance_stakes(st2, st2["alliances"][0], 1).contains("ENDS BY ITSELF"):
		_fail("an unlimited pact was given an end date in the prompt")

	# The OFFER must state what it binds the reader to, or approving is blind.
	var st3: Dictionary = _diplo_state(4, [1, -1, -1])
	st3["current_turn"] = 12
	st3["negotiations"] = [{"negotiation_id": "neg_0", "player_a": 1, "player_b": 0,
		"approved_by": [1], "last_modified_by": 1, "created_turn": 11, "expires_turn": 21,
		"group_id": "grp_0",
		"terms": AllianceRules.make_terms(ShipTypes.ALLIANCE_NOTICE_LONG,
			ShipTypes.ALLIANCE_TERM_LONG, 0, 0, 0, 0)}]
	var opts: String = LlmPromptBuilder.diplomacy_options(st3)
	if not opts.contains("runs %dt" % ShipTypes.ALLIANCE_TERM_LONG):
		_fail("the OFFER option does not state the term it would bind the reader to:\n%s" % opts)


## ToDo #175 / AL-97 — THE CHOICE HAS TO BE VISIBLE WHERE IT IS MADE.
##
## Measured in `docs/sim-runs/pact-term-174-llm`: the model set a contract number in 30 of 100 proposals
## and wrote the default in 27 of those 30; the LONG rung never appeared in eight games. The one term
## sentence that DID stand at the option — the bloc-fixed date — is quoted verbatim in four of the seven
## reasons that mention a term at all. So the model reads the option and not the rulebook, for the fourth
## time in this feature (#115, #120, #123).
func _test_position_stands_at_the_option() -> void:
	# ⚠ Three systems for the candidate, not one: the first version of this test used a board where the
	# candidate held a single star, asserted `size0.5x`, and failed — 1/6 is 0.2x. A fixture whose numbers
	# were guessed rather than computed would have been "fixed" by loosening the assertion.
	var st: Dictionary = _diplo_state(6, [1, 1, 1])
	var opts: String = LlmPromptBuilder.diplomacy_options(st)
	# The magnitude both branches threshold on, at the option instead of derivable from two other blocks.
	if not opts.contains("mine6sys"):
		_fail("the candidate option does not state the viewer's own size:\n%s" % opts)
	# ⚠ ToDo #176 — as a BOUND, not as a fact. The numerator is fog-limited and the denominator is not,
	# so the figure is too small in 93 % of cases (measured over `docs/sim-runs/pact-position-175`
	# against the true system counts). A bare "size0.5x" asserted a precision the number does not have.
	if not opts.contains("size>=0.5x"):
		_fail("the candidate option does not state the size RELATION as a lower bound:\n%s" % opts)
	var exact := RegEx.new()
	exact.compile("size[0-9]")
	if exact.search(opts) != null:
		_fail("the size is still stated as an exact figure somewhere:\n%s" % opts)
	# And that the two fields exist here at all, with their rest position named.
	if not opts.contains("YOURS to set here"):
		_fail("nothing at the candidate option says the contract numbers can be set:\n%s" % opts)
	# ⚠ A magnitude, never a recommendation (§7.13): a rule that names the rung to pick would have
	# replaced the persona, which is the one thing this option exists to let diverge.
	for banned in ["ask for a SHORT", "you should", "recommended"]:
		if opts.contains(banned):
			_fail("the option RECOMMENDS a rung ('%s') — that is a score, not a magnitude" % banned)

	# When the bloc fixes the date the two clauses must not BOTH appear: one says the fields are yours,
	# the other that they are ignored, and together they are a contradiction at the decision point.
	var bloc_st: Dictionary = _diplo_state(6, [1, 1, 1])
	bloc_st["alliances"] = [_pact("al_0", 0, 2, 40, 5, 5)]
	bloc_st["players_info"] = [{"id": 0, "is_eliminated": false}, {"id": 1, "is_eliminated": false},
		{"id": 2, "is_eliminated": false}]
	var bloc_opts: String = LlmPromptBuilder.diplomacy_options(bloc_st)
	if bloc_opts.contains("FIXED by the bloc") and bloc_opts.contains("YOURS to set here"):
		_fail("a bloc-fixed candidate was told BOTH that the term is fixed and that it is his to set")

	# The ablation has to take both halves away together — the magnitude and the invitation are ONE
	# intervention, and an arm that keeps half of it measures neither version.
	OS.set_environment("WRS_ABLATE", "pact_position")
	var off: String = LlmPromptBuilder.diplomacy_options(_diplo_state(6, [1, 1, 1]))
	OS.set_environment("WRS_ABLATE", "")
	if off.contains("size>=0.5x") or off.contains("mine6sys") or off.contains("YOURS to set here"):
		_fail("WRS_ABLATE=pact_position left part of the position at the option:\n%s" % off)
	# Positive control: the seen-count must SURVIVE the ablation, or the switch is removing more than it
	# claims and the arm would be comparing two different option formats.
	if not off.contains("seen3sys"):
		_fail("the ablation also removed the partner's own size — it takes away more than #175 added")


## Ein Brett mit Kandidat UND offenem Angebot: nur dann sind die volle und die negotiate-freie Liste
## beide nichtleer, und der Vergleich der beiden Zweige prueft ueberhaupt etwas (#180).
func _offer_state() -> Dictionary:
	var st: Dictionary = _diplo_state(4, [1, 1, 1])
	st["players_info"] = [{"id": 0, "is_eliminated": false}, {"id": 1, "is_eliminated": false},
		{"id": 2, "is_eliminated": false}]
	st["negotiations"] = [{"negotiation_id": "neg_0", "player_a": 2, "player_b": 0,
		"approved_by": [2], "last_modified_by": 2, "created_turn": 28, "expires_turn": 38,
		"group_id": "grp_0",
		"terms": AllianceRules.make_terms(ShipTypes.ALLIANCE_NOTICE_MID,
			ShipTypes.ALLIANCE_TERM_MID, 0, 0, 0, 0)}]
	return st


## A board the heuristic will want a pact on: `mine` own systems, `owners` one known system each.
func _diplo_state(mine: int, owners: Array) -> Dictionary:
	var owned: Array = []
	for i in range(mine):
		owned.append({"position": Vector2(i * 5, 0), "owner_id": 0, "fighter_count": 10,
			"bomber_count": 0, "system_id": 100 + i})
	var known: Array = []
	for k in range(owners.size()):
		known.append({"position": Vector2(60.0 + k * 5.0, 0), "owner_id": int(owners[k]),
			"fighter_count": 10, "bomber_count": 0, "system_id": 200 + k})
	# ⚠ Only two players in the table, and that is not tidiness. With five, `_choose_alliance_partner`
	# picks an UNSCOUTED one — it prefers the smaller partner and an unseen player counts as zero — so the
	# contract came out MID and the test would have been measuring the partner choice, not the contract.
	var infos: Array = []
	for i in range(2):
		infos.append({"id": i, "is_eliminated": false})
	return {
		"player_id": 0, "tactic": Player.AiTactic.BALANCED, "current_turn": 30,
		"owned_systems": owned, "known_systems": known, "my_fleets": [],
		"alliances": [], "negotiations": [], "players_info": infos,
		"own_dominance": 0.7, "allied_victory": true, "ruleset": Ruleset.new(),
		"new_ai_state": {"alliance_cooldowns": {}, "attacker_history": {}},
	}


func _fail(msg: String) -> void:
	_fails.append(msg)
	print("[term]   FAIL ", msg)


## Ein Brettzustand, der nur so viel traegt, wie die Grammatik davon liest: eigene Systeme und das,
## was der Spieler von fremden weiss. Kein Fixture-Ersatz fuer den echten `_build_state` — die
## Grammatik liest genau diese drei Schluessel.
func _grammar_state(own_id: int, target_ids: Array) -> Dictionary:
	var owned: Array = []
	var sys := StarSystem.new()
	sys.system_id = own_id
	owned.append(sys)
	var known: Array = []
	for t in target_ids:
		known.append({"system_id": int(t), "owner_id": 1})
	return {"player_id": 0, "owned_systems": owned, "known_systems": known, "alliances": []}
