extends SceneTree

## FUT-49 §8 Stufe 3a — joining a bloc needs EVERY current member's consent (AL-01a).
##
## Drives the real engine path (`main.gd`'s hotseat alliance functions), not a fixture, because the point
## of this rule is what the engine *does* with an approval — whether the pact forms. A test against
## AllianceRules alone would confirm the arithmetic and miss the wiring, which is precisely the half that
## was broken in #45: the rule was right, but the engine and the options disagreed about it.
##
## Terms are zero-payment throughout, so `_hotseat_logistics_complete` is trivially satisfied and each
## check isolates the approval rule rather than the ship-transfer machinery (covered elsewhere).
##
## Run:  godot --headless --script res://tools/bloc_join_test.gd

const MainScript = preload("res://scripts/main.gd")

var _fails: Array[String] = []


func _init() -> void:
	_check_pair_still_forms_with_two()
	_check_join_needs_every_member()
	_check_one_refusal_kills_it()
	_check_same_bloc_cannot_negotiate()
	_check_notice_period_blocks_joining()

	var ok := _fails.is_empty()
	print("[join] RESULT %s — a bloc admits a newcomer only unanimously%s" % [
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


## The rule itself: p0-p1 are a bloc; p2 negotiates with p1, and p0 has to consent although it signs
## nothing. Approving in the other order too, so the check does not depend on who answers first.
func _check_join_needs_every_member() -> void:
	for consenter_first in [false, true]:
		var m = _game()
		m.alliances = [_pact("al_0", 0, 1)]
		_propose(m, 2, 1)
		var order: Array = [0, 2, 1] if consenter_first else [2, 1, 0]
		for idx in range(order.size()):
			var who: int = order[idx]
			_approve(m, who)
			var formed: bool = m.alliances.size() > 1
			if idx < order.size() - 1 and formed:
				_fail("the pact formed after %d of 3 approvals (order %s)" % [idx + 1, str(order)])
				break
			if idx == order.size() - 1 and not formed:
				_fail("unanimous approval did not form the pact (order %s)" % str(order))
		# And the result really is one bloc of three, or the consent was asked for nothing.
		if m.alliances.size() > 1 and m._bloc_members(0) != [0, 1, 2]:
			_fail("after the join the bloc is %s, not [0,1,2]" % str(m._bloc_members(0)))
		m.free()


## A member who does not want the newcomer cancels — that is the refusal, and it must end the negotiation
## rather than leave it hanging until it expires.
func _check_one_refusal_kills_it() -> void:
	var m = _game()
	m.alliances = [_pact("al_0", 0, 1)]
	_propose(m, 2, 1)
	_approve(m, 2)
	_approve(m, 1)
	m.current_player = 0
	m._hotseat_alliance_cancel(m.alliance_negotiations[0]["negotiation_id"])
	if not m.alliance_negotiations.is_empty():
		_fail("a bloc member's refusal left the negotiation open")
	if m.alliances.size() != 1:
		_fail("the pact formed despite a member refusing — got %s" % str(m.alliances))
	m.free()


## Control on the other side: the rule must still block something, or "everyone may propose" would pass
## every check above. Someone already in your bloc — directly or through a chain — is not a partner.
func _check_same_bloc_cannot_negotiate() -> void:
	var m = _game()
	m.alliances = [_pact("al_0", 0, 1), _pact("al_1", 1, 2)]
	_propose(m, 0, 2)   # p2 is in p0's bloc via p1
	if not m.alliance_negotiations.is_empty():
		_fail("a negotiation opened between two members of the same bloc")
	_propose(m, 0, 3)   # ...while an outsider is still reachable
	if m.alliance_negotiations.size() != 1:
		_fail("an outsider could not be approached — the block is too wide")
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
	m._hotseat_alliance_negotiate(target, 3, 0, 0, 0, 0)


func _approve(m, who: int) -> void:
	if m.alliance_negotiations.is_empty():
		return
	m.current_player = who
	m._hotseat_alliance_approve(m.alliance_negotiations[0]["negotiation_id"])


func _fail(msg: String) -> void:
	_fails.append(msg)
	print("[join] FAIL — %s" % msg)
