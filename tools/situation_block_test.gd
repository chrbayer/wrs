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
		print("[situ] RESULT PASS — position, darkness, growth room, borders, intel age, direction tags")
		quit(0)
		return
	for f in _fails:
		print("[situ] FAIL — %s" % f)
	print("[situ] RESULT FAIL")
	quit(1)
