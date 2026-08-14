extends SceneTree

## FUT-49 §7.10 / Stufe 3′a — a bloc is a CLIQUE, and an admission is a GROUP of bilateral negotiations
## that form together or not at all.
##
## The rule this replaces let ONE pact form while the other members merely consented, which left the
## newcomer and the distant member in one bloc for victory and revolts while `_are_allied` between them
## stayed false — they could attack each other. So the decisive check here is not "did something form"
## but "is EVERY pair allied afterwards".
##
## Drives the real engine path (`main.gd`'s hotseat alliance functions), not a fixture, because the point
## is what the engine *does* with an approval. A test against AllianceRules alone would confirm the
## arithmetic and miss the wiring — precisely the half that was broken in #45.
##
## Terms are zero-payment throughout, so `_hotseat_logistics_complete` is trivially satisfied and each
## check isolates the approval rule rather than the ship-transfer machinery (covered elsewhere).
##
## Run:  godot --headless --script res://tools/bloc_join_test.gd

const MainScript = preload("res://scripts/main.gd")

var _fails: Array[String] = []


func _init() -> void:
	_check_pair_still_forms_with_two()
	_check_join_makes_a_clique()
	_check_one_refusal_kills_the_group()
	_check_same_bloc_cannot_negotiate()
	_check_notice_period_blocks_joining()
	_check_one_admission_at_a_time()
	_check_lone_players_keep_parallel_offers()
	_check_newcomer_takes_over_the_notice()
	_check_notice_blocks_the_whole_bloc()
	_check_leaving_ends_every_own_pact()

	var ok := _fails.is_empty()
	print("[join] RESULT %s — admission atomic+queued+clique, on the bloc's terms; leaving is total%s" % [
		"PASS" if ok else "FAIL", "" if ok else " (%d check(s) failed)" % _fails.size()])
	quit(0 if ok else 1)


## Control. Without this the other checks could all pass on an engine that simply never forms anything.
func _check_pair_still_forms_with_two() -> void:
	var m = _game()
	_propose(m, 0, 1)
	_approve(m, 0)
	if not m.alliances.is_empty():
		_fail("a pact formed on ONE signature")
	_approve(m, 1)
	if m.alliances.size() != 1:
		_fail("a plain two-player pact did not form after both approved — got %s" % str(m.alliances))
	m.free()


## The rule itself: p0-p1 are a bloc, p2 applies. That opens TWO negotiations — p2 with p0 and p2 with
## p1 — and nothing forms until both are settled by both their parties.
func _check_join_makes_a_clique() -> void:
	var m = _game()
	m.alliances = [_pact("al_0", 0, 1)]
	_propose(m, 2, 1)
	if m.alliance_negotiations.size() != 2:
		_fail("an application to a two-member bloc opened %d negotiation(s), expected 2"
			% m.alliance_negotiations.size())
		m.free()
		return
	# Settle one pair completely; still nothing may form — that is what "atomic" means.
	var first: String = m.alliance_negotiations[0]["negotiation_id"]
	_approve_neg(m, m.alliance_negotiations[0]["player_a"], first)
	_approve_neg(m, m.alliance_negotiations[0]["player_b"], first)
	if m.alliances.size() > 1:
		_fail("a pact formed while the other pair of the group was still open")
	# Settle the second → both form at once.
	var second: String = m.alliance_negotiations[1]["negotiation_id"]
	_approve_neg(m, m.alliance_negotiations[1]["player_a"], second)
	_approve_neg(m, m.alliance_negotiations[1]["player_b"], second)
	if m.alliances.size() != 3:
		_fail("expected 3 pacts (a clique of three), got %d" % m.alliances.size())
	# THE point: every pair is allied, so non-aggression agrees with victory and revolts.
	for pair in [[0, 1], [0, 2], [1, 2]]:
		if not m._are_allied(pair[0], pair[1]):
			_fail("p%d and p%d are in one bloc but not allied — the clique is incomplete"
				% [pair[0], pair[1]])
	if m._bloc_members(0) != [0, 1, 2]:
		_fail("after the join the bloc is %s, not [0,1,2]" % str(m._bloc_members(0)))
	m.free()


## A member that does not want the newcomer cancels ITS OWN negotiation, and that ends the whole
## admission — otherwise a half-admission would sit there unable to complete until it expires.
func _check_one_refusal_kills_the_group() -> void:
	var m = _game()
	m.alliances = [_pact("al_0", 0, 1)]
	_propose(m, 2, 1)
	# p2 and p1 agree on their pair...
	var settle: String = ""
	for n in m.alliance_negotiations:
		if n["player_a"] == 1 or n["player_b"] == 1:
			if n["player_a"] == 2 or n["player_b"] == 2:
				settle = n["negotiation_id"]
	_approve_neg(m, 1, settle)
	_approve_neg(m, 2, settle)
	# ...but p0 refuses in its own.
	for n in m.alliance_negotiations:
		if (n["player_a"] == 0 or n["player_b"] == 0) and n["negotiation_id"] != settle:
			m.current_player = 0
			m._hotseat_alliance_cancel(n["negotiation_id"], "human")
			break
	if not m.alliance_negotiations.is_empty():
		_fail("a refusal left %d negotiation(s) of the group open" % m.alliance_negotiations.size())
	if m.alliances.size() != 1:
		_fail("the admission went through despite a refusal — %d pacts" % m.alliances.size())
	m.free()


## Control on the other side: the rule must still block something, or "everyone may propose" would pass
## every check above. Someone already in your bloc — directly or through a chain — is not a partner.
func _check_same_bloc_cannot_negotiate() -> void:
	# FIVE players, because with four a bloc of three plus the outsider IS every active player and AL-01b
	# would bar the approach — the check would then pass for the wrong reason.
	var m = _game()
	m.player_count = 5
	m.alliances = [_pact("al_0", 0, 1), _pact("al_1", 1, 2)]
	_propose(m, 0, 2)   # p2 is in p0's bloc via p1
	if not m.alliance_negotiations.is_empty():
		_fail("a negotiation opened between two members of the same bloc")
	_propose(m, 0, 3)   # ...while an outsider is still reachable
	# A bloc of three approaching one outsider is 3 x 1 = three bilateral negotiations, not one.
	if m.alliance_negotiations.size() != 3:
		_fail("approaching an outsider opened %d negotiation(s), expected 3 (one per member)"
			% m.alliance_negotiations.size())
	m.free()


## AL-23a keeps its teeth: a player serving notice may not join a bloc, or it would drag the partner it is
## walking out on along with it.
func _check_notice_period_blocks_joining() -> void:
	var m = _game()
	var terminating := _pact("al_0", 0, 1)
	terminating["status"] = "terminating"
	m.alliances = [terminating]
	_propose(m, 0, 2)
	if not m.alliance_negotiations.is_empty():
		_fail("a player under notice opened a new negotiation")
	m.free()


func _pact(id: String, a: int, b: int) -> Dictionary:
	return {"id": id, "player_a": a, "player_b": b, "status": "active", "formed_turn": 1,
		"notice_rounds": 2, "terminated_by": -1, "termination_turn": -1}


func _game():
	var m = MainScript.new()
	m.player_count = 4
	m.current_turn = 10
	m.alliances = []
	m.alliance_negotiations = []
	m._game_logger = load("res://scripts/game_logger.gd").new()
	return m


## Zero payments on both sides — logistics is complete by definition, so only approval is under test.
func _propose(m, initiator: int, target: int) -> void:
	m.current_player = initiator
	m._hotseat_alliance_negotiate(target, AllianceRules.make_terms(3, 0, 0, 0, 0, 0))


func _approve(m, who: int) -> void:
	if m.alliance_negotiations.is_empty():
		return
	m.current_player = who
	m._hotseat_alliance_approve(m.alliance_negotiations[0]["negotiation_id"])


func _approve_neg(m, who: int, neg_id: String) -> void:
	m.current_player = who
	m._hotseat_alliance_approve(neg_id)


func _fail(msg: String) -> void:
	_fails.append(msg)
	print("[join] FAIL — %s" % msg)


## Stufe 3′b — a bloc handles ONE application at a time. Two at once would each have been agreed against
## a bloc that did not yet contain the other's newcomer, leaving every member owing a pact nobody opened.
func _check_one_admission_at_a_time() -> void:
	var m = _game()
	m.player_count = 5
	m.alliances = [_pact("al_0", 0, 1)]
	_propose(m, 2, 1)                       # p2 applies to the bloc {0,1}
	var after_first: int = m.alliance_negotiations.size()
	if after_first != 2:
		_fail("the first application opened %d negotiation(s), expected 2" % after_first)
	_propose(m, 3, 1)                       # p3 applies while p2's admission is open
	if m.alliance_negotiations.size() != after_first:
		_fail("a second application was accepted while the first was open — %d negotiations now"
			% m.alliance_negotiations.size())
	# Control 1: the FIRST applicant may still restate its terms; the queue must not lock the open group.
	# ⚠ Restated via a PAYMENT, not the notice period — since 3′c the latter comes from the bloc and is
	# not the applicant's to change, so using it here would test the wrong rule.
	m.current_player = 2
	m._hotseat_alliance_negotiate(1, AllianceRules.make_terms(4, 0, 6, 0, 0, 0))
	if m.alliance_negotiations.size() != after_first:
		_fail("re-proposing to the same partner disturbed the open group")
	var restated := false
	for n in m.alliance_negotiations:
		if (n["player_a"] == 1 or n["player_b"] == 1) and (n["player_a"] == 2 or n["player_b"] == 2):
			var mine_f: int = int(n["terms"]["pay_a_fighters"] if n["player_a"] == 2
				else n["terms"]["pay_b_fighters"])
			restated = mine_f == 6
	if not restated:
		_fail("the applicant could not restate its own terms while its group was open")
	# Control 2: once the group is gone, the next applicant gets in.
	m.alliance_negotiations.clear()
	_propose(m, 3, 1)
	if m.alliance_negotiations.size() != 2:
		_fail("after the first admission ended, the next applicant was still refused")
	m.free()


## Two unallied players keep today's behaviour — several parallel offers, because there is no bloc yet
## whose members could be dragged into an admission they never negotiated.
func _check_lone_players_keep_parallel_offers() -> void:
	var m = _game()
	m.player_count = 5
	_propose(m, 0, 1)
	_propose(m, 0, 2)
	if m.alliance_negotiations.size() != 2:
		_fail("an unallied player could not hold two parallel offers — got %d"
			% m.alliance_negotiations.size())
	m.free()


## Stufe 3′c — the notice period belongs to the bloc. A newcomer takes it over and cannot make joining
## conditional on shortening it, which would cut a protection the sitting members agreed among themselves.
func _check_newcomer_takes_over_the_notice() -> void:
	var m = _game()
	m.player_count = 5
	var pact := _pact("al_0", 0, 1)
	pact["notice_rounds"] = 7
	m.alliances = [pact]
	m.current_player = 2
	m._hotseat_alliance_negotiate(1, AllianceRules.make_terms(1, 0, 0, 0, 0, 0))   # p2 applies asking for notice 1
	if m.alliance_negotiations.is_empty():
		_fail("the application was refused outright")
		m.free()
		return
	for n in m.alliance_negotiations:
		if int(n["terms"]["notice_rounds"]) != 7:
			_fail("a pair of the admission carries notice %d, not the bloc's 7"
				% int(n["terms"]["notice_rounds"]))
	# Control: between two UNALLIED players the proposer's own figure still applies, or the rule above
	# would pass simply because everything is forced to one value.
	var h = _game()
	h.player_count = 5
	h.current_player = 0
	h._hotseat_alliance_negotiate(1, AllianceRules.make_terms(3, 0, 0, 0, 0, 0))
	if int(h.alliance_negotiations[0]["terms"]["notice_rounds"]) != 3:
		_fail("two unallied players could not set their own notice period — got %d"
			% int(h.alliance_negotiations[0]["terms"]["notice_rounds"]))
	m.free()
	h.free()


## Stufe 3′c, second half — no admission while ANY member of either bloc is serving notice. The newcomer
## would otherwise be bound to the departing member for the remaining rounds, having negotiated with
## nobody about it.
func _check_notice_blocks_the_whole_bloc() -> void:
	var m = _game()
	m.player_count = 5
	# Bloc {0,1,2} as a clique; p0 is leaving, so its two pacts are terminating.
	var a01 := _pact("al_0", 0, 1); a01["status"] = "terminating"
	var a02 := _pact("al_1", 0, 2); a02["status"] = "terminating"
	m.alliances = [a01, a02, _pact("al_2", 1, 2)]
	_propose(m, 3, 2)   # p3 applies via p2, who is NOT the one leaving
	if not m.alliance_negotiations.is_empty():
		_fail("an admission opened while a member of the bloc was under notice")
	# Control: the same bloc without a notice takes the application.
	a01["status"] = "active"
	a02["status"] = "active"
	_propose(m, 3, 2)
	if m.alliance_negotiations.size() != 3:
		_fail("without a notice the application should open 3 pairs — got %d"
			% m.alliance_negotiations.size())
	m.free()


## Stufe 3′d — leaving concerns the WHOLE bloc. Which pact was clicked is immaterial: the member drops
## every pact it holds, the rest stay allied among themselves.
##
## This is what keeps the bloc a clique. Were single pacts terminable, A could drop C while both stayed
## connected through B — one bloc for victory and revolts, yet free to attack each other, which is the
## hole AL-01a closes.
func _check_leaving_ends_every_own_pact() -> void:
	var m = _game()
	m.alliances = [_pact("al_0", 0, 1), _pact("al_1", 0, 2), _pact("al_2", 1, 2)]
	m.current_player = 0
	m._hotseat_alliance_terminate("al_0", "human")   # p0 clicks the pact with p1
	for al in m.alliances:
		var involves_0: bool = al["player_a"] == 0 or al["player_b"] == 0
		var want := "terminating" if involves_0 else "active"
		if str(al["status"]) != want:
			_fail("pact %s is '%s', expected '%s' after p0 left" % [al["id"], al["status"], want])
	# The remaining two stay allied, so the bloc splits rather than dissolving.
	if not m._are_allied(1, 2):
		_fail("the members left behind stopped being allied")
	# Control: someone not in the pact cannot make anyone leave.
	var h = _game()
	h.alliances = [_pact("al_0", 0, 1)]
	h.current_player = 2
	h._hotseat_alliance_terminate("al_0", "human")
	if str(h.alliances[0]["status"]) != "active":
		_fail("an outsider terminated a pact it is not part of")
	m.free()
	h.free()
