extends SceneTree

## FUT-49 / ToDo #151 — ENTRY and EXIT must not contradict each other, for ANY persona.
##
## ⚠ This is a PROPERTY test with a COVERAGE GUARD, and both halves exist because of specific failures.
##
## The property: if the entry signs with X, the exit must not want to leave X on the very same board. Three
## spot-checked repairs (#147, #149, #150) each fixed a real inconsistency, and the first two moved the
## measured churn by nothing, because the condition that actually fired was one nobody had enumerated.
##
## The coverage guard: the first version of this test passed immediately — and it passed because its boards
## could not reach two of the exit rules at all. A green property test over a grid that never exercises the
## rule proves nothing, which is the single most expensive mistake of this whole work. So the test now
## asserts that every reason the exit can name is REACHED by the grid, and fails if one is not. A rule that
## no board can trigger is either dead code or an untested rule; both are findings, not passes.
##
## ⚠ WHAT THIS TEST CANNOT SEE, stated so the next reader does not trust it further than it goes: the
## property is ONE-SIDED. It catches an entry that signs what the exit would drop; it says nothing about
## an entry STRICTER than its exit, because refusing a pact never contradicts anything. That direction is
## not free, though — it costs alliances, and ToDo #152 found exactly such a case hiding behind a green
## run here: the entry treated any past attack as an absolute veto where the exit treats the same record
## as a discount, which by turn 71-80 barred 95 % of all candidates. If pacts are too RARE, this test is
## the wrong instrument; measure the funnel (`tools/analyze_alliance_funnel.py`) instead.
##
## Run: godot --headless --script res://tools/alliance_consistency_test.gd

## ⚠ `weaker_rival_free` is deliberately absent: the coverage guard proved it unreachable (0 of 11664
## boards, #149 having given it reason (1)'s own condition), and it was removed rather than kept green.
const REASONS := ["outgrows_me", "fenced_me_in", "allied_with_my_attacker",
	"endgame_deadlock", "endgame_betray"]

var _fails: Array[String] = []
var _seen_reason: Dictionary = {}
var _checked := 0
var _signed := 0


func _init() -> void:
	for tactic in [Player.AiTactic.BALANCED, Player.AiTactic.FORTRESS, Player.AiTactic.ECONOMY]:
		for mine in [2, 3, 5]:
			for theirs in [1, 2, 3, 4, 6, 8]:
				for free in [0, 1, 3]:
					for third in [0, 1, 3]:
						# ToDo #152 — THREE values, not two: no attack, an OLD one (memory only, which
						# discounts patience) and a CURRENT one (which vetoes a pact). Two values could not
						# tell those apart, and when the veto moved from `attacker_history` to
						# `recent_attackers` the coverage guard reported `allied_with_my_attacker`
						# unreachable within the minute — the grid had gone stale, not the rule.
						for record in [0, 1, 2]:
							for near in [true, false]:
								for bloc in [false, true]:
									for alive in [4, 3, 2]:
										_check(tactic, mine, theirs, free, third, record, near,
											bloc, alive)
	# ⚠ ToDo #177 — A SECOND SWEEP, FOR COVERAGE ONLY, and the guard is what forced it.
	#
	# Since the entry stopped judging size (#177) and the fixture started carrying AL-84's baseline, the
	# grid above can no longer make `outgrows_me` fire: every board's baseline IS its current ratio, so
	# nothing has WIDENED. The guard reported the reason unreachable within the minute — the same way it
	# caught two genuinely dead rules before. It was right: the grid could not express "the ally grew".
	#
	# These boards express it, by carrying a baseline from BEFORE the growth. They are deliberately kept
	# out of the contradiction check: the entry decision they would be paired with was taken on a
	# different board — the one where the ally was still small — so calling it a contradiction would be
	# comparing two different moments and blaming the earlier one for the later one.
	for tactic2 in [Player.AiTactic.BALANCED, Player.AiTactic.ECONOMY]:
		for mine2 in [2, 4]:
			for theirs2 in [4, 8]:
				var grown := _state(tactic2, mine2, theirs2, 1, 1, 0, true, false, 4, true)
				var base_then: float = float(theirs2) / float(mine2) - 1.0   # they have since widened
				grown["new_ai_state"]["ally_baseline"] = {1: maxf(0.0, base_then)}
				var r2: String = AiController._terminate_reason(grown, 1)
				if r2 != "":
					_seen_reason[r2] = int(_seen_reason.get(r2, 0)) + 1
	print("[cons] %d Bretter, %d Unterschriften" % [_checked, _signed])
	var missing: Array = []
	for r in REASONS:
		var n: int = int(_seen_reason.get(r, 0))
		print("[cons] Grund %-24s von der Prüfung erreicht: %d" % [r, n])
		if n == 0:
			missing.append(r)
	var ok := true
	if not missing.is_empty():
		ok = false
		print("[cons] FAIL — unreachable exit reason(s): %s. A rule no board can trigger is dead code or"
			% ", ".join(missing))
		print("[cons]        an untested rule — either way the green above would have been meaningless.")
	for f in _fails.slice(0, 10):
		print("[cons] FAIL — %s" % f)
	if _fails.size() > 10:
		print("[cons] … and %d more of the same" % (_fails.size() - 10))
	if not _fails.is_empty():
		ok = false
		print("[cons] FAIL — %d boards where the entry signs what the exit drops at once" % _fails.size())
	if ok:
		print("[cons] RESULT PASS — every reason reachable, no board contradicts itself")
	else:
		print("[cons] RESULT FAIL")
	quit(0 if ok else 1)


## One board. p1 is the candidate partner, p2 a third player, plus `free` unclaimed stars.
## `near` puts everyone inside MAX_SYSTEM_DISTANCE; with `near == false` the free stars and the third
## player sit out of reach, which is the only way `fenced_me_in` can arise at all.
## `bloc` allies the partner with p2 — the shape that made the grievance rule a landmine (#151).
func _state(tactic: int, mine: int, theirs: int, free: int, third: int, record: int, near: bool,
		bloc: bool, alive: int, allied: bool) -> Dictionary:
	# record: 0 = clean, 1 = p2 attacked me long ago, 2 = p2 is attacking me now.
	var far: float = UniverseGenerator.MAX_SYSTEM_DISTANCE * 4.0
	var owned: Array = []
	for i in range(mine):
		owned.append({"position": Vector2(i * 5, 0), "owner_id": 0, "fighter_count": 10,
			"bomber_count": 0, "system_id": 100 + i})
	var known: Array = []
	for k in range(theirs):
		known.append({"position": Vector2(60 + k * 5, 0), "owner_id": 1, "fighter_count": 10,
			"bomber_count": 0, "system_id": 200 + k})
	for k in range(third):
		known.append({"position": Vector2((120 + k * 5) if near else (far + k * 5), 0), "owner_id": 2,
			"fighter_count": 10, "bomber_count": 0, "system_id": 300 + k})
	for k in range(free):
		known.append({"position": Vector2((180 + k * 5) if near else (far * 2 + k * 5), 0),
			"owner_id": -1, "fighter_count": 0, "bomber_count": 0, "system_id": 400 + k})
	var infos: Array = []
	for i in range(4):
		infos.append({"id": i, "is_eliminated": i >= alive})
	var als: Array = []
	if allied:
		als.append({"id": "al_0", "player_a": 0, "player_b": 1, "status": "active", "formed_turn": 29})
	if bloc:
		als.append({"id": "al_1", "player_a": 1, "player_b": 2, "status": "active", "formed_turn": 20})
	return {
		"player_id": 0, "tactic": tactic, "current_turn": 30,
		"owned_systems": owned, "known_systems": known, "my_fleets": [],
		"alliances": als, "negotiations": [], "players_info": infos,
		"own_dominance": 1.0, "allied_victory": false, "ruleset": Ruleset.new(),
		"new_ai_state": {
			"alliance_cooldowns": {},
			"attacker_history": ({2: 3} if record > 0 else {}),
			"recent_attackers": ({2: ShipTypes.ALLY_ATTACK_VETO_TURNS} if record == 2 else {}),
			# ⚠ ToDo #177 — the SIGNED board carries the baseline AL-84 records, because the engine always
			# does: it is written on the first turn a pact exists and rebuilt from the live alliance list
			# every turn afterwards. Without it `_lead_is_real` takes its documented fallback and judges
			# size ABSOLUTELY, so this fixture used to ask the exit a question the engine never asks —
			# and once the entry stopped judging size at all (#177), 1980 boards read as a contradiction
			# that cannot occur in a running game.
			#
			# The baseline is the ratio AT SIGNING, which is exactly what the engine stores, so the rule
			# still fires here whenever the ally has WIDENED — the teeth are in the growth, not in the
			# size. The fallback path itself stays guarded, by `run_checks.sh hdip`, which asserts the
			# state builder writes a baseline for an active pact.
			"ally_baseline": ({1: float(theirs) / float(mine)} if (allied and mine > 0) else {}),
		},
	}


func _check(tactic: int, mine: int, theirs: int, free: int, third: int, record: int, near: bool,
		bloc: bool, alive: int) -> void:
	_checked += 1
	var before := _state(tactic, mine, theirs, free, third, record, near, bloc, alive, false)
	var accepts: bool = AiController._offer_refusal_reason(before, tactic, 1, {}).is_empty()
	var proposes: bool = AiController._choose_alliance_partner(before, tactic) == 1
	# Coverage is counted over ALL boards with the pact in place, signed or not: the question "can this
	# rule fire at all" is about the rule, not about how the board was reached.
	var after := _state(tactic, mine, theirs, free, third, record, near, bloc, alive, true)
	var reason: String = AiController._terminate_reason(after, 1)
	if reason != "":
		_seen_reason[reason] = int(_seen_reason.get(reason, 0)) + 1
	if not (accepts or proposes):
		return
	_signed += 1
	if reason != "":
		_fails.append(("persona %d, mine=%d theirs=%d free=%d third=%d rec=%d near=%s bloc=%s alive=%d — "
			+ "%s, then leaves for `%s`") % [tactic, mine, theirs, free, third, record, str(near),
			str(bloc), alive, ("accepts" if accepts else "proposes"), reason])
