extends SceneTree

## Shared-sensor blip regression test (AL-49a).
##
## An alliance shares radar detections: a contact only ONE partner's sensors can reach still shows
## up for the other. What makes a contact useful is two blips one turn apart — the bright current
## position plus the dim previous one — because only the pair reveals heading and speed, and only
## then can it be intercepted (EF-20). The Phase 4 shared-detection branches wrote just the bright
## blip for a long time, so an ally-provided contact was a dot with no direction.
##
## Board: p0's star is far away in the corner, p1 (p0's ally) sits right where p2's fleet arrives.
## Only p1's sensors can see it, so every blip p0 gets here came through the alliance.
##
## Run:  godot --headless --script res://tools/ally_blip_test.gd

const MainScript = preload("res://scripts/main.gd")

const ALLIED := [{"id": "al_1", "player_a": 0, "player_b": 1, "status": "active",
	"notice_rounds": 1, "formed_turn": 0, "terminated_by": -1, "termination_turn": -1}]


func _init() -> void:
	var ok := true
	var detail := ""

	# ── With the alliance: p0 must get BOTH the bright and the dim blip from p1's sensors
	var allied_blips: Dictionary = _run(ALLIED)
	var bright := ""
	var dim := ""
	for key in allied_blips:
		if str(key).begins_with("dim_"):
			dim = key
		else:
			bright = key
	if bright == "":
		ok = false
		detail += "no shared blip at all — Phase 4 detection broken; "
	elif dim == "":
		ok = false
		detail += "shared blip has no dim trail — heading/speed unreadable, no intercept; "
	else:
		if dim != "dim_" + bright:
			ok = false
			detail += "dim key %s does not pair with %s; " % [dim, bright]
		var b: Dictionary = allied_blips[bright]
		var d: Dictionary = allied_blips[dim]
		if int(d["turn"]) != int(b["turn"]) - 1:
			ok = false
			detail += "dim blip is not one turn behind the bright one; "
		if (b["pos"] as Vector2).distance_to(d["pos"]) < 1.0:
			ok = false
			detail += "dim blip sits on top of the bright one — no direction readable; "
		if int(d["owner_id"]) != 2 or int(b["owner_id"]) != 2:
			ok = false
			detail += "blip owner is not the detected player; "

	# ── Negative control: without the alliance p0 is out of range and must see nothing
	var alone: Dictionary = _run([])
	if not alone.is_empty():
		ok = false
		detail += "p0 saw the contact WITHOUT an alliance (%d entries) — the test proves nothing; " % alone.size()

	print("[blip] RESULT %s — allied sensors share both blips (AL-49a) — %s" % [
		"PASS" if ok else "FAIL",
		detail if detail != "" else "bright + dim trail shared, nothing leaks without the alliance"])
	quit(0 if ok else 1)


## Builds the board, runs the server-side scan for p0, returns p0's blip memory.
func _run(alliances: Array) -> Dictionary:
	var game = MainScript.new()
	game.server_mode = true
	game.current_turn = 2
	game.alliances = alliances
	game.stations = []

	var s0 := StarSystem.new()   # p0 — far corner, its own sensors reach nothing
	s0.system_id = 0
	s0.owner_id = 0
	s0.position = Vector2(0, 0)
	var s1 := StarSystem.new()   # p1 — p0's ally, the contact arrives here
	s1.system_id = 1
	s1.owner_id = 1
	s1.position = Vector2(1000, 0)
	var s2 := StarSystem.new()   # p2 — the hostile origin
	s2.system_id = 2
	s2.owner_id = 2
	s2.position = Vector2(1000, 600)
	var sys_list: Array[StarSystem] = [s0, s1, s2]   # main.systems is a typed Array
	game.systems = sys_list

	# p2 attacks p1: departs turn 0, arrives turn 2. At current_turn 2 the segment ends ON s1
	# (distance 0, well inside the 50 + 1.5*20 = 80px star radius) and started at the midpoint.
	var f := Fleet.new(2, 20, 2, 1, 0, 600.0)
	f.departure_turn = 0
	f.arrival_turn = 2
	var fleet_list: Array[Fleet] = [f]               # likewise typed
	game.fleets_in_transit = fleet_list

	game.update_blip_memory_for_player(0)
	var out: Dictionary = (game._mp_blip_memory.get(0, {}) as Dictionary).duplicate(true)
	game.free()
	return out
