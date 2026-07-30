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

	_verdict()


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
		print("[situ] RESULT PASS — the block names the right corner, edge and centre")
		quit(0)
		return
	for f in _fails:
		print("[situ] FAIL — %s" % f)
	print("[situ] RESULT FAIL")
	quit(1)
