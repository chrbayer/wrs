extends SceneTree

## AL-69 unit test — persona-gated betrayal in AiController._evaluate_terminate_alliance.
##     godot --headless --script res://tools/al69_test.gd
##
## The MP diplomacy scenario proves the heuristic diplomacy code RUNS on the server (AI-80). This proves
## it DECIDES correctly, which a live game cannot pin down: a scripted game degenerates (a passive human
## collapses the map into a terminal 1v1, where every persona legitimately breaks a pact), so the
## opportunistic-vs-loyal distinction has to be tested on the pure function with the alive-count
## controlled. `_evaluate_terminate_alliance(state, partner)` is static and side-effect-free — ideal.
##
## The claims (allied_victory OFF, so betray-to-win is in play):
##   * terminal deadlock (2 alive): EVERY persona breaks — a permanent draw is no one's goal (AL-69a)
##   * opportunistic (>=3 alive, own ahead): BALANCED breaks at 1.3x, ECONOMY only at 1.6x, FORTRESS NEVER
##   * the core AL-69b line: in the exact spot where BALANCED betrays, FORTRESS stays loyal

class Sys:
	var fighter_count: int
	var bomber_count: int
	# ⚠ ToDo #161 — without this, `AllianceRules._pos()` threw on every own system (11 script errors per
	# run) and `front_situation()` handed `_terminate_reason` a border and a free-star count built from
	# nothing. No assertion here depended on it — this file tests betrayal and self-protection, and the
	# fence rule cannot fire on these boards anyway because p2 borders us and is not an ally — but a rule
	# that silently reads garbage is a mine for the next one that looks at `free_near` or `border`.
	#
	# ZERO on purpose, not a made-up layout: it is exactly what the failing call effectively produced, so
	# the fixture keeps the meaning it has always had instead of quietly becoming a different board.
	var position: Vector2 = Vector2.ZERO
	func _init(f: int, b: int = 0) -> void:
		fighter_count = f
		bomber_count = b

var _fail := 0

## Build a minimal state: we are p0, allied with p1, with p2/p3 as the rest of the table.
## own_fighters sets our strength; partner_fighters sets p1's (via a known system it owns).
## ⚠ ToDo #150 — `partner_systems` was added because "much stronger" is measured in SYSTEMS now, not in
## fighters. The old fixture expressed it as a fleet ratio, which is what the removed check read; systems
## are production and therefore the path to the victory threshold, and they do not swing every turn.
func _own(fighters: int, count: int) -> Array:
	var out: Array = []
	for i in range(count):
		out.append(Sys.new(fighters))
	return out


func _state(tactic: int, alive: int, own_fighters: int, partner_fighters: int,
		partner_systems: int = 1, own_systems: int = 1) -> Dictionary:
	var players_info: Array = []
	for i in range(4):
		players_info.append({"is_eliminated": i >= alive})   # p0..p(alive-1) alive, rest eliminated
	# p1 (partner) and p2 (a rival) are visible; p1 owns `partner_fighters`, p2 is a small enemy so the
	# enemy list is non-empty without creating a conflict of interest (p2 is not p1's ally).
	var known := []
	for k in range(partner_systems):
		known.append({"system_id": 10 + k, "owner_id": 1, "fighter_count": partner_fighters,
			"bomber_count": 0})
	known.append({"system_id": 20, "owner_id": 2, "fighter_count": 5, "bomber_count": 0})
	return {
		"player_id": 0,
		"tactic": tactic,
		"owned_systems": _own(own_fighters, own_systems),
		"my_fleets": [],
		"known_systems": known,
		"players_info": players_info,
		"alliances": [{"player_a": 0, "player_b": 1, "status": "active", "id": "al_1"}],
		"allied_victory": false,
		"new_ai_state": {},
		"current_turn": 20,
	}

func _check(label: String, got: bool, want: bool) -> void:
	var ok := got == want
	if not ok:
		_fail += 1
	print("[al69]   %s  %s  (got %s, want %s)" % ["PASS" if ok else "FAIL", label, got, want])

func _init() -> void:
	var F := Player.AiTactic.FORTRESS
	var B := Player.AiTactic.BALANCED
	var E := Player.AiTactic.ECONOMY

	# Terminal deadlock — only p0 and its ally p1 remain: every persona breaks (AL-69a).
	_check("FORTRESS breaks the terminal 1v1 deadlock",
		AiController._evaluate_terminate_alliance(_state(F, 2, 100, 100), 1), true)
	_check("BALANCED breaks the terminal 1v1 deadlock",
		AiController._evaluate_terminate_alliance(_state(B, 2, 100, 100), 1), true)

	# Opportunistic zone — 3 alive, we are moderately ahead (own 130 vs partner 100 = 1.3x).
	# This is the exact spot the personas diverge (AL-69b):
	_check("BALANCED betrays opportunistically at 1.3x (3 alive)",
		AiController._evaluate_terminate_alliance(_state(B, 3, 130, 100), 1), true)
	_check("FORTRESS stays LOYAL where BALANCED betrays (AL-69b)",
		AiController._evaluate_terminate_alliance(_state(F, 3, 130, 100), 1), false)
	_check("ECONOMY needs 1.6x, not 1.3x — stays at 1.3x",
		AiController._evaluate_terminate_alliance(_state(E, 3, 130, 100), 1), false)
	_check("ECONOMY betrays once clearly dominant (1.6x)",
		AiController._evaluate_terminate_alliance(_state(E, 3, 160, 100), 1), true)

	# Four still alive — even a big lead does not license a FORTRESS (or BALANCED) betrayal: the
	# opportunistic clause is gated to <=3 players left.
	_check("FORTRESS never betrays with 4 alive, even far ahead",
		AiController._evaluate_terminate_alliance(_state(F, 4, 300, 100), 1), false)
	_check("BALANCED does not betray with 4 alive (gate is <=3)",
		AiController._evaluate_terminate_alliance(_state(B, 4, 300, 100), 1), false)

	# Self-protection (AL-62) is separate from betray-to-win: a partner grown far stronger is dropped by
	# anyone, including FORTRESS — this is defensive, not opportunistic.
	# ToDo #150: "much stronger" in SYSTEMS — six of theirs against four of mine is 1.5x, which is
	# FORTRESS's self-protection threshold.
	# ⚠ ToDo #159 — was 3:2, and had to double. `ALLY_LEAD_MIN_GAP` now wants the lead to be real in
	# systems as well as in ratio, and at 3:2 it is one single star. The persona threshold this case is
	# named for is unchanged; only the board had to stop being a rounding artefact.
	_check("FORTRESS drops a partner that became much stronger (>=1.5x SYSTEMS)",
		AiController._evaluate_terminate_alliance(_state(F, 100, 100, 100, 6, 4), 1), true)
	# ⚠ ...and a bigger FLEET alone is not enough any more: fleets swing every turn, systems do not.
	_check("FORTRESS keeps a partner with equal systems but a much bigger fleet",
		AiController._evaluate_terminate_alliance(_state(F, 100, 100, 600, 1, 1), 1), false)

	print("[al69] RESULT %s — %s" % ["PASS" if _fail == 0 else "FAIL",
		"all persona-gated cases hold" if _fail == 0 else ("%d case(s) failed" % _fail)])
	quit(0 if _fail == 0 else 1)
