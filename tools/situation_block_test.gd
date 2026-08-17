extends SceneTree

# FUT-49 §6 / Stufe 1a — the situation block tells the model where it sits in the UNIVERSE.
#
# Why this needs a test at all: the value comes from `UniverseGenerator.generation_bounds()`, which the
# human has seen as a dashed rectangle since turn 1 — but the model was only ever told the bounds of what
# it can SEE, i.e. its own neighbourhood, from which a corner is not derivable. A silent regression here
# (bounds empty, centroid wrong, buckets inverted) would put a plausible-sounding but false sentence in
# every prompt, which is worse than saying nothing.
#
# Drives the real producer (LlmPromptBuilder.situation_block), and every case carries its own control:
# a corner must read as that corner, and the centre must NOT read as a corner.
#
# Run:  godot --headless --script res://tools/situation_block_test.gd

var _fails: Array[String] = []


func _init() -> void:
	var b: Rect2 = UniverseGenerator.generation_bounds()
	if b.size.x <= 0.0 or b.size.y <= 0.0:
		_fail("generation_bounds() is empty — the whole block would silently disappear")
		_verdict()
		return

	# Corners: one system parked deep in each, named by the direction a player would say out loud.
	var inset := Vector2(b.size.x * 0.1, b.size.y * 0.1)
	_expect(_at(b.position + inset), "NORTH-WEST corner", "top-left")
	_expect(_at(Vector2(b.end.x - inset.x, b.position.y + inset.y)), "NORTH-EAST corner", "top-right")
	_expect(_at(Vector2(b.position.x + inset.x, b.end.y - inset.y)), "SOUTH-WEST corner", "bottom-left")
	_expect(_at(b.end - inset), "SOUTH-EAST corner", "bottom-right")

	# Edge, not corner: centred on one axis only.
	_expect(_at(Vector2(b.get_center().x, b.position.y + inset.y)), "NORTH edge", "top middle")
	_expect(_at(Vector2(b.position.x + inset.x, b.get_center().y)), "WEST edge", "left middle")

	# Control: the centre must not be reported as a corner, or every case above would pass trivially.
	var mid: String = LlmPromptBuilder.situation_block(_state([_at(b.get_center())[0]]))
	if not "CENTRE" in mid:
		_fail("centre of the map does not read as centre — got: %s" % mid.strip_edges())
	if "corner" in mid:
		_fail("centre of the map reported as a corner — the buckets are wrong")

	# An empire spread over two opposite corners averages to the middle. Stated so nobody later "fixes"
	# it into reporting one of the two corners: the centroid IS the honest answer for a spread empire.
	var spread: String = LlmPromptBuilder.situation_block(
		_state([_at(b.position + inset)[0], _at(b.end - inset)[0]]))
	if "corner" in spread:
		_fail("an empire spread across opposite corners reported as sitting in a corner")

	# No systems at all (eliminated / not yet placed) must yield nothing rather than a wrong sentence.
	if LlmPromptBuilder.situation_block(_state([])) != "":
		_fail("a player without systems still gets a situation block")

	_check_darkness(b)
	_check_growth_room(b)
	_check_borders_and_age(b)
	_check_direction_tags(b)
	_check_option_marks(b)
	_check_alliance_stakes(b)
	_verdict()


## 1b — the direction you have seen NOTHING in. A statement about your own ignorance, so it must follow
## what you know, not what is there. Control: with knowledge on both sides, nothing is called dark.
func _check_darkness(b: Rect2) -> void:
	var west := Vector2(b.position.x + b.size.x * 0.1, b.get_center().y)
	var east := Vector2(b.end.x - b.size.x * 0.1, b.get_center().y)
	var only_west: String = LlmPromptBuilder.situation_block(_state([{"position": west}]))
	if not "NOTHING in the" in only_west or not "EAST" in only_west:
		_fail("1b: knowing only the west should report the EAST as unseen — got: %s" % only_west.strip_edges())
	var both: Dictionary = _state([{"position": west}])
	both["known_systems"] = [{"owner_id": 1, "position": east, "seen_turn": 5}]
	var s_both: String = LlmPromptBuilder.situation_block(both)
	if "EAST" in s_both and "NOTHING" in s_both:
		_fail("1b: the east is known, yet still reported as unseen")


## 1c — growth room: for every KNOWN unclaimed system, whose territory is nearest.
func _check_growth_room(b: Rect2) -> void:
	var mine := Vector2(b.position.x + b.size.x * 0.15, b.get_center().y)
	var theirs := Vector2(b.end.x - b.size.x * 0.15, b.get_center().y)
	var st: Dictionary = _state([{"position": mine}])
	st["known_systems"] = [
		{"owner_id": 1, "position": theirs, "seen_turn": 5},
		# two neutrals hugging my side, one hugging theirs
		{"owner_id": -1, "position": mine + Vector2(30, 0), "seen_turn": 5},
		{"owner_id": -1, "position": mine + Vector2(0, 30), "seen_turn": 5},
		{"owner_id": -1, "position": theirs + Vector2(-30, 0), "seen_turn": 5},
	]
	var out: String = LlmPromptBuilder.situation_block(st)
	if not "2 nearest to you" in out:
		_fail("1c: expected 2 neutrals nearest to me — got: %s" % out.strip_edges())
	if not "1 to p1" in out:
		_fail("1c: expected 1 neutral nearest to p1 — got: %s" % out.strip_edges())


## 1d — border width per rival, and 1e — how old the picture is. Control for 1e: fresh intel says nothing.
func _check_borders_and_age(b: Rect2) -> void:
	var mine := b.get_center()
	var near := mine + Vector2(UniverseGenerator.MAX_SYSTEM_DISTANCE * 0.5, 0)
	var st: Dictionary = _state([{"position": mine}, {"position": mine + Vector2(0, 20)}])
	st["current_turn"] = 30
	# seen just now: no staleness line, but a border line
	st["known_systems"] = [{"owner_id": 1, "position": near, "seen_turn": 30}]
	var fresh: String = LlmPromptBuilder.situation_block(st)
	if not "borders you along 2" in fresh:
		_fail("1d: two of my systems are within range of p1 — got: %s" % fresh.strip_edges())
	if "turns old" in fresh:
		_fail("1e: intel seen this very turn reported as stale")
	st["known_systems"] = [{"owner_id": 1, "position": near, "seen_turn": 12}]
	var stale: String = LlmPromptBuilder.situation_block(st)
	if not ("18 turns old" in stale and "turn 12" in stale):
		_fail("1e: an 18-turn-old picture is not reported — got: %s" % stale.strip_edges())


## 1f — the tag AT THE SYSTEM, in the SAME vocabulary as the overview. Without it the block can inform
## posture but never target choice, because the options carry only coordinates and the model would have to
## do the arithmetic itself. Controls: the centre must not claim a compass sector, a system with known
## territory beyond it must not be called `edge`, and a distant rival must not count as adjoining.
func _check_direction_tags(b: Rect2) -> void:
	var sw := Vector2(b.position.x + b.size.x * 0.12, b.end.y - b.size.y * 0.12)
	var near_foe := sw + Vector2(70.0, -40.0)
	var st := {"player_id": 0, "current_turn": 20,
		"known_systems": [{"owner_id": 1, "position": near_foe, "seen_turn": 20}]}

	var corner: String = LlmPromptBuilder._dir_tag(sw, st)
	if not " SW" in corner:
		_fail("1f: a south-west system is not tagged SW — got '%s'" % corner)
	if not "faces p1" in corner:
		_fail("1f: an adjoining rival is not named — got '%s'" % corner)
	if not "edge" in corner:
		_fail("1f: nothing is known beyond it, yet it is not marked edge — got '%s'" % corner)

	# Control: the centre gets no compass sector and never an edge mark.
	var mid: String = LlmPromptBuilder._dir_tag(b.get_center(), st)
	if "SW" in mid or "NE" in mid:
		_fail("1f: the centre claims a compass sector — got '%s'" % mid)
	if "edge" in mid:
		_fail("1f: the centre is marked as an edge — got '%s'" % mid)

	# Control: with known territory further out, `edge` must disappear.
	var beyond := Vector2(b.position.x + b.size.x * 0.03, b.end.y - b.size.y * 0.03)
	var st2 := {"player_id": 0, "current_turn": 20,
		"known_systems": [{"owner_id": 2, "position": beyond, "seen_turn": 20}]}
	if "edge" in LlmPromptBuilder._dir_tag(sw, st2):
		_fail("1f: still marked edge although a known system lies beyond it")

	# Control: a rival on the far side of the map does not adjoin anything.
	var st3 := {"player_id": 0, "current_turn": 20,
		"known_systems": [{"owner_id": 1, "position": b.position, "seen_turn": 20}]}
	if "faces p1" in LlmPromptBuilder._dir_tag(b.end - Vector2(5, 5), st3):
		_fail("1f: a rival across the whole map counted as adjoining")


## 1g — the mark sits ON THE OPTION and carries a QUANTITY.
##
## The first version put a label there (`opens-dark`): it appeared on 378 options and was cited 0 times in
## 141 decisions. What the model actually argues with are magnitudes — production 64%, estDef 45%,
## arrival turn 46%, dominance 72% — so a label had nothing to be weighed against. It now counts the
## unseen map sectors a system would REVEAL, i.e. what capturing it buys.
func _check_option_marks(b: Rect2) -> void:
	# An empire in the west, the east unexplored: the count must RISE toward the dark, or it carries no
	# information. A constant would pass any "the mark is present" check while telling the model nothing.
	var owned: Array = []
	for i in range(4):
		owned.append({"position": Vector2(b.position.x + b.size.x * 0.15,
			b.position.y + b.size.y * (0.2 + 0.2 * i))})
	var st := {"player_id": 0, "current_turn": 10, "owned_systems": owned, "known_systems": []}
	var home: String = LlmPromptBuilder._opt_dir_tag(
		Vector2(b.position.x + b.size.x * 0.2, b.get_center().y), st)
	var dark: String = LlmPromptBuilder._opt_dir_tag(
		Vector2(b.position.x + b.size.x * 0.8, b.get_center().y), st)
	var n_home := _count(home)
	var n_dark := _count(dark)
	if n_dark <= n_home:
		_fail("1g: the count does not rise toward the unexplored (%d at home vs %d in the dark)" % [n_home, n_dark])
	if not " E" in dark:
		_fail("1g: an eastern target is not tagged E — got '%s'" % dark)
	if "faces p" in dark:
		_fail("1g: the option mark repeats the owner, which the option already names — got '%s'" % dark)

	# Control: surrounded by own systems there is nothing new to reveal, so no count at all.
	var dense: Array = []
	for gx in range(5):
		for gy in range(5):
			dense.append({"position": Vector2(b.position.x + b.size.x * (0.1 + 0.2 * gx),
				b.position.y + b.size.y * (0.1 + 0.2 * gy))})
	var full := {"player_id": 0, "current_turn": 10, "owned_systems": dense, "known_systems": []}
	if _count(LlmPromptBuilder._opt_dir_tag(b.get_center(), full)) != 0:
		_fail("1g: still promises unseen ground although the whole map is known")

	# The diplomacy half: how broadly they border, and how many known neutrals sit nearer to THEM.
	var mine := Vector2(b.position.x + b.size.x * 0.2, b.get_center().y)
	var far := Vector2(b.end.x - b.size.x * 0.2, b.get_center().y)
	var dst := {"player_id": 0, "current_turn": 10,
		"owned_systems": [{"position": mine}, {"position": mine + Vector2(0, 20)}],
		"known_systems": [
			{"owner_id": 1, "position": mine + Vector2(60, 0), "seen_turn": 10},
			{"owner_id": -1, "position": far, "seen_turn": 10},
		]}
	# ToDo #108: the option now names the CONSEQUENCE, not the partner. Four facts, of which the first
	# three carry the decision — security freed, growth room left, and whom they press on.
	var ps: String = LlmPromptBuilder.partner_situation(dst, 1)
	# ToDo #115: the same facts in the ATTACK-TARGET shape — compact tokens plus a binary verdict, where
	# #108's prose failed (4 citations in 234 decisions). `estDef` is an input, `CAN-TAKE` is a verdict.
	if not "frees2" in ps:
		_fail("1g/diplo: security not stated as a frees<N> token — got '%s'" % ps)
	if not ("VIABLE" in ps or "TRAP" in ps):
		_fail("1g/diplo: no VERDICT on the option — that is the part CAN-TAKE plays — got '%s'" % ps)
	# ⚠ TWO fixtures, not one `or`: the free star in `dst` lies nearer to p1, so this IS the trap case
	# and must say so outright. A single or-condition passed either way and proved nothing.
	if not "TRAP-no-room" in ps:
		_fail("1g/diplo: growth room is gone but the verdict is not TRAP — got '%s'" % ps)
	# ...and the ordinary case must state what REMAINS, with a number.
	var roomy := dst.duplicate(true)
	roomy["known_systems"] = [
		{"owner_id": 1, "position": mine + Vector2(60, 0), "seen_turn": 10},
		{"owner_id": -1, "position": mine + Vector2(-40, 0), "seen_turn": 10, "system_id": 7,
			"production_rate": 5},
	]
	var rs: String = LlmPromptBuilder.partner_situation(roomy, 1)
	if not "keeps1" in rs:
		_fail("1g/diplo: remaining growth room not stated as a keeps<N> token — got '%s'" % rs)
	if not "VIABLE" in rs:
		_fail("1g/diplo: room remains, so the verdict must be VIABLE — got '%s'" % rs)
	if not "seen1sys" in ps:
		_fail("1g/diplo: how much of them you can see is not stated — got '%s'" % ps)
	# ⚠ ToDo #177 — `TRAP-outgrown` is GONE, and this fixture now asserts its ABSENCE. #148 added it on
	# the argument that a reason to leave is a reason not to sign; AL-84 then removed the exit's reaction
	# to an always-large ally, and a 1600-game probe showed the move PAYS for the small player (eliminated
	# 46 % against 29 %, but winning 11 % against 6 %, almost all of it shared — 0.121 expected points
	# against 0.083 under 3/1/0). A verdict that condemns a profitable move is worse than none.
	# What carries the fact now is `size>=<X>x`, a magnitude (§7.13, and the AL-88 precedent).
	var giant := {"player_id": 0, "current_turn": 10,
		"owned_systems": [{"position": mine}, {"position": mine + Vector2(10, 0)}],
		"known_systems": [
			{"owner_id": 1, "position": mine + Vector2(60, 0), "seen_turn": 10},
			{"owner_id": 1, "position": mine + Vector2(70, 0), "seen_turn": 10},
			{"owner_id": 1, "position": mine + Vector2(80, 0), "seen_turn": 10},
			{"owner_id": 1, "position": mine + Vector2(90, 0), "seen_turn": 10},
			# ⚠ free room deliberately LEFT, so this fixture cannot pass as TRAP-no-room by accident —
			# it must be the size that condemns the pact, not the geometry.
			{"owner_id": -1, "position": mine + Vector2(-40, 0), "seen_turn": 10, "system_id": 9,
				"production_rate": 5},
		]}
	var big: String = LlmPromptBuilder.partner_situation(giant, 1)
	if "TRAP-outgrown" in big:
		_fail("1g/diplo: the size VERDICT is back — it condemns a move measured to pay (#177): '%s'" % big)
	# The fact itself must survive as a magnitude, or removing the verdict would have removed the
	# information with it.
	if not "size>=2.0x" in big:
		_fail("1g/diplo: a partner at 2.0x carries no size MAGNITUDE — got '%s'" % big)
	if not "VIABLE" in big:
		_fail("1g/diplo: with room left and no size verdict the option must read VIABLE — got '%s'" % big)
	if "TRAP-no-room" in big:
		_fail("1g/diplo: the fixture leaves a free star, so TRAP-no-room means it is testing the wrong "
			+ "thing — got '%s'" % big)
	# ⚠ ToDo #162 — and the ABSOLUTE floor from AL-84. One system of mine against two of theirs is 2.0x
	# and a single star; the heuristic has refused to call that a reason since #160, and a verdict that
	# still condemned it would strike out at the entry what the exit no longer objects to.
	var tiny := {"player_id": 0, "current_turn": 10,
		"owned_systems": [{"position": mine}],
		"known_systems": [
			{"owner_id": 1, "position": mine + Vector2(60, 0), "seen_turn": 10},
			{"owner_id": 1, "position": mine + Vector2(70, 0), "seen_turn": 10},
			{"owner_id": -1, "position": mine + Vector2(-40, 0), "seen_turn": 10, "system_id": 11,
				"production_rate": 5},
		]}
	# ⚠ ToDo #165 — WHAT THIS CANDIDATE DID TO ME, at the option rather than in the digest. The heuristic
	# refuses such an offer outright (AL-77) and 46.4 % of all incoming offers come from such a player, so
	# nearly every entry decision turns on it. It was in the REPUTATION & GRUDGES block, which #108/#115
	# measured at 0 citations in 392 decisions.
	var hostile := {"player_id": 0, "current_turn": 30,
		"owned_systems": [{"position": mine}, {"position": mine + Vector2(10, 0)}],
		"known_systems": [
			{"owner_id": 1, "position": mine + Vector2(60, 0), "seen_turn": 30},
			{"owner_id": -1, "position": mine + Vector2(-40, 0), "seen_turn": 30, "system_id": 12,
				"production_rate": 5},
		],
		"relations": [{"a": 1, "t": 0, "attacks": 2, "systems_taken": 1, "betrayals": [],
			"gifts": 0, "last_turn": 26}]}
	# ⚠ ToDo #139 — and that they already said no. AL-91's cooldown hides the option for a few turns;
	# afterwards it simply reappeared with nothing to say it had been declined before. That was the
	# original complaint: the model learns the option stands again, never that it was refused.
	var told_no := hostile.duplicate(true)
	told_no["relations"] = []
	told_no["new_ai_state"] = {"refused_by": {1: 14}}
	told_no["current_turn"] = 20        # 6 Runden her: nach der Sperrfrist (5), im Gedaechtnisfenster (15)
	var no_s: String = LlmPromptBuilder.partner_situation(told_no, 1)
	if not "said-no-t14" in no_s:
		_fail("1g/diplo: a partner that already refused carries no mark — the option reappears as if "
			+ "nothing had happened: '%s'" % no_s)
	# ⚠ CONTROL: someone who never refused must not carry it, or the mark says nothing.
	var never := hostile.duplicate(true)
	never["relations"] = []
	never["new_ai_state"] = {"refused_by": {2: 14}}
	if "said-no" in LlmPromptBuilder.partner_situation(never, 1):
		_fail("1g/diplo: p1 was marked as having refused although only p2 did — the record is per player")
	# ⚠ CONTROL: the mark must LAPSE. `refused_by` never forgets, so without a window it would sit on
	# every candidate by the late game — the wallpaper #120/#123 measured as inert. And the window has to
	# be LONGER than AL-91's cooldown, or the mark would never be visible at all: the option is hidden
	# while the cooldown runs.
	var stale_no := hostile.duplicate(true)
	stale_no["relations"] = []
	stale_no["new_ai_state"] = {"refused_by": {1: 14}}
	stale_no["current_turn"] = 14 + ShipTypes.ALLY_REFUSAL_MEMORY_TURNS + 1
	if "said-no" in LlmPromptBuilder.partner_situation(stale_no, 1):
		_fail("1g/diplo: a refusal from long ago still stands at the option — it accumulates and never "
			+ "forgets, so this ends as a mark on every candidate")
	if ShipTypes.ALLY_REFUSAL_MEMORY_TURNS <= ShipTypes.ALLIANCE_REJECT_COOLDOWN_TURNS:
		_fail("1g/diplo: the refusal memory is not longer than the cooldown, so the mark can never be "
			+ "seen — the option is hidden for exactly those turns")

	var host_s: String = LlmPromptBuilder.partner_situation(hostile, 1)
	if not "hit-me3x-t26" in host_s:
		_fail("1g/diplo: a candidate that attacked me four turns ago carries no mark — the heuristic "
			+ "REFUSES this offer and the model reads it nowhere: '%s'" % host_s)
	# ⚠ CONTROL: outside ALLY_ATTACK_VETO_TURNS the entry veto lifts, and so must the mark — AL-77 is
	# recency vetoes, memory only discounts.
	var stale_h := hostile.duplicate(true)
	stale_h["current_turn"] = 26 + ShipTypes.ALLY_ATTACK_VETO_TURNS + 1
	if "hit-me" in LlmPromptBuilder.partner_situation(stale_h, 1):
		_fail("1g/diplo: the mark still stands after the veto window has passed — a former enemy is "
			+ "exactly who a pact is most worth having with (AL-77)")
	# ⚠ CONTROL: an act I committed against THEM is not a reason to distrust them.
	var mine_did := hostile.duplicate(true)
	mine_did["relations"] = [{"a": 0, "t": 1, "attacks": 2, "systems_taken": 1, "betrayals": [],
		"gifts": 0, "last_turn": 26}]
	if "hit-me" in LlmPromptBuilder.partner_situation(mine_did, 1):
		_fail("1g/diplo: my OWN attack on them was reported as theirs on me — the ledger is directed")

	var tiny_s: String = LlmPromptBuilder.partner_situation(tiny, 1)
	if "TRAP-outgrown" in tiny_s:
		_fail("1g/diplo: the size verdict is back (#177): '%s'" % tiny_s)
	if not "VIABLE" in tiny_s:
		_fail("1g/diplo: with the size verdict withdrawn and room left, the option must read VIABLE — "
			+ "got '%s'" % tiny_s)
	# The magnitude has to MOVE with the board, or it is a constant dressed as information.
	var mild := giant.duplicate(true)
	mild["known_systems"] = (giant["known_systems"] as Array).slice(0, 3) + [
		{"owner_id": -1, "position": mine + Vector2(-40, 0), "seen_turn": 10, "system_id": 9,
			"production_rate": 5}]
	var mildly: String = LlmPromptBuilder.partner_situation(mild, 1)
	if "TRAP-outgrown" in mildly:
		_fail("1g/diplo: the size verdict is back (#177) — got '%s'" % mildly)
	if not "size>=1.5x" in mildly:
		_fail("1g/diplo: 3 against 2 systems must read as 1.5x — got '%s'" % mildly)

	# ⚠ Never scouted: a token saying so, but NO verdict — judging an unknown player VIABLE would be a
	# verdict without grounds, and that is worse than saying nothing.
	var uns: String = LlmPromptBuilder.partner_situation(dst, 3)
	if not "unseen" in uns:
		_fail("1g/diplo: a never-seen player is not marked as unknown — got '%s'" % uns)
	if "VIABLE" in uns or "TRAP" in uns:
		_fail("1g/diplo: a verdict was passed on a player never scouted — got '%s'" % uns)

	# ⚠ THE case #108 exists for: a partner who does not border me at all, but presses on my rival.
	# Before, this produced an EMPTY string — the most valuable ally rendered as the blankest option.
	var boxed := {"player_id": 0, "current_turn": 10,
		"owned_systems": [{"position": mine}],
		"known_systems": [
			{"owner_id": 1, "position": mine + Vector2(300, 0), "seen_turn": 10},   # my oppressor
			{"owner_id": 2, "position": mine + Vector2(400, 0), "seen_turn": 10},   # far side of p1
		]}
	var lev: String = LlmPromptBuilder.partner_situation(boxed, 2)
	if not "squeezes-p1" in lev:
		_fail("1g/diplo: a distant partner pressing on my rival is not marked — got '%s'" % lev)
	if not "frees0" in lev:
		_fail("1g/diplo: claims to free a border that does not exist — got '%s'" % lev)

	# The wiring, not just the helper — 1f failed because a correct helper sat in the wrong place.
	var infos: Array = []
	for i in range(3):
		infos.append({"id": i, "is_eliminated": false})
	var wst := dst.duplicate(true)
	wst["current_turn"] = 9
	wst["players_info"] = infos
	wst["alliances"] = []
	wst["negotiations"] = []
	wst["contested_ids"] = []
	wst["new_ai_state"] = {}
	wst["ruleset"] = Ruleset.new()
	var opts: String = LlmPromptBuilder.diplomacy_options(wst)
	if not "negotiate to propose" in opts:
		_fail("1g/diplo: no partner option at all — the check would prove nothing")
	elif not "frees" in opts:
		_fail("1g/diplo: the partner OPTION does not carry the situation — helper right, placement wrong")


## The terminate/affirm option must carry NUMBERS, like every other option does.
##
## Measured over 18 terminations: only 56 % were argued in the reason at all, and the scoring stage did not
## improve it — because that option carried no magnitude while every attack option carries prod/estDef/t.
func _check_alliance_stakes(b: Rect2) -> void:
	var mine := Vector2(b.position.x + b.size.x * 0.2, b.get_center().y)
	var al := {"id": "al_0", "player_a": 0, "player_b": 1, "status": "active",
		"formed_turn": 6, "notice_rounds": 3}
	var st := {"player_id": 0, "current_turn": 20, "allied_victory": true,
		"owned_systems": [{"position": mine}],
		"known_systems": [
			{"owner_id": 1, "position": mine + Vector2(60, 0), "seen_turn": 20},
			{"owner_id": 1, "position": mine + Vector2(0, 60), "seen_turn": 20},
		]}
	var tag: String = LlmPromptBuilder.alliance_stakes(st, al, 1)
	if not "held 14t" in tag:
		_fail("stakes: the pact's age is missing or wrong — got '%s'" % tag)
	# ⚠ #118's lesson applied to my own test: assert the MEANING, not my wording. This used to demand the
	# exact string "binds you both 3t", so rewording the line for #120 broke a check about whether the
	# price is stated at all. Length and prohibition are what the model needs; the phrasing is free.
	if not "3t" in tag:
		_fail("stakes: the notice LENGTH — the actual price of breaking early — is missing: '%s'" % tag)
	if not ("attack" in tag and ("NEITHER" in tag or "neither" in tag)):
		_fail("stakes: #120 — the notice period does not say attacking stays barred during it: '%s'" % tag)
	if not "they hold 2 systems" in tag:
		_fail("stakes: the ally's visible strength is missing — got '%s'" % tag)
	var gap: int = ShipTypes.SCORE_SOLO_WIN - ShipTypes.SCORE_SHARED_WIN
	if not ("scores %d more" % gap) in tag:
		_fail("stakes: what breaking EARNS (the point gap) is missing — got '%s'" % tag)

	# Control: with no shared win possible there is no point gap to quote — the model must not be told
	# about a margin against an outcome the rules do not offer.
	var st2 := st.duplicate(true)
	st2["allied_victory"] = false
	if "scores" in LlmPromptBuilder.alliance_stakes(st2, al, 1):
		_fail("stakes: quotes a sharing margin although no shared win exists")

	# The wiring: the ALLY line itself must carry it, not just the helper.
	var infos: Array = []
	for i in range(3):
		infos.append({"id": i, "is_eliminated": false})
	var wst := st.duplicate(true)
	wst["players_info"] = infos
	wst["alliances"] = [al]
	wst["negotiations"] = []
	wst["contested_ids"] = []
	wst["new_ai_state"] = {}
	wst["ruleset"] = Ruleset.new()
	wst["relations"] = [{"a": 1, "t": 0, "attacks": 2, "systems_taken": 0, "betrayals": [], "gifts": 0, "last_turn": 19}]
	var opts: String = LlmPromptBuilder.diplomacy_options(wst)
	if not "terminate to break it" in opts:
		_fail("stakes: no ALLY option at all — the check would prove nothing")
	elif not ("3t" in opts and "attack" in opts):
		_fail("stakes: the ALLY OPTION does not carry the numbers — helper right, placement wrong")


## Number in a "revealsN-unseen" mark, or 0 when the mark is absent.
func _count(tag: String) -> int:
	var re := RegEx.new()
	re.compile("reveals([0-9]+)-unseen")
	var m := re.search(tag)
	return int(m.get_string(1)) if m else 0


func _at(pos: Vector2) -> Array:
	return [{"position": pos}]


func _state(owned: Array) -> Dictionary:
	return {"owned_systems": owned, "known_systems": [], "player_id": 0, "current_turn": 5}


func _expect(owned: Array, want: String, what: String) -> void:
	var got: String = LlmPromptBuilder.situation_block(_state(owned))
	if not want in got:
		_fails.append("%s should read as '%s' — got: %s" % [what, want, got.strip_edges()])


func _fail(msg: String) -> void:
	_fails.append(msg)


func _verdict() -> void:
	if _fails.is_empty():
		print("[situ] RESULT PASS — situation block, tags at the system, and marks on the options")
		quit(0)
		return
	for f in _fails:
		print("[situ] FAIL — %s" % f)
	print("[situ] RESULT FAIL")
	quit(1)
