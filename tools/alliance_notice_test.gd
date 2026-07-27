extends SceneTree

## Notice-period semantics (AL-23a / AL-23b, #60).
##
## Terminating an alliance used to end it outright in every respect that mattered: every consumer
## demanded status == "active", so the moment notice was given the two could shoot at each other,
## lost shared vision, lost combined waves and allied garrison. `notice_rounds` was left as nothing
## but a lockout on taking a new partner — a notice period that binds nothing.
##
## The rule now has two halves, and they pull in opposite directions on purpose:
##   AL-23a  the alliance still BINDS during the notice period (no combat, garrison, gifts) — both
##           sides, symmetrically.
##   AL-23b  shared VISION ends at once for the side that GAVE the notice, and only for them. The
##           terminator picks the moment, so keeping sight would hand the party walking out a free
##           reconnaissance window against a partner who by then knows an attack is coming.
##
## Checked on both alliance shapes, because an MP client never sees player_a/player_b (#56) and has
## to work off the personalised `i_terminated` flag instead.
##
## Run:  godot --headless --script res://tools/alliance_notice_test.gd

const MainScript = preload("res://scripts/main.gd")

var _fails: Array[String] = []


func _init() -> void:
	_test_engine_shape()
	_test_client_shape()
	_test_serializer()
	_test_personalization()

	var ok := _fails.is_empty()
	print("[notice] RESULT %s — notice period binds both sides, vision ends only for the terminator%s" % [
		"PASS" if ok else "FAIL", "" if ok else " (%d check(s) failed)" % _fails.size()])
	quit(0 if ok else 1)


## Engine shape (SP, hotseat, savegames, server-side game copy): p0 gave notice on the p0↔p1 pact.
func _test_engine_shape() -> void:
	var m = MainScript.new()
	m.alliances = [{"id": "al_1", "player_a": 0, "player_b": 1, "status": "terminating",
		"terminated_by": 0, "termination_turn": 5, "notice_rounds": 2, "formed_turn": 1}]

	# AL-23a — still bound, both ways.
	if not m._are_allied(0, 1) or not m._are_allied(1, 0):
		_fail("engine: _are_allied() false during the notice period — the pact stopped binding")
	if not (1 in m._get_ally_ids(0)) or not (0 in m._get_ally_ids(1)):
		_fail("engine: binding ally list empty during the notice period")

	# AL-23b — vision asymmetric.
	if 1 in m._get_vision_ally_ids(0):
		_fail("engine: the side that GAVE notice still shares vision")
	if not (0 in m._get_vision_ally_ids(1)):
		_fail("engine: the side that RECEIVED notice lost vision too")

	# AL-23a exception: a SHARED WIN needs an intact alliance. Both victory forms must agree —
	# the conquest one (last two survivors, _alliance_intact) and the dominance one (combined
	# production). The conquest branch ran on _are_allied() at first and so would still have fired
	# during the notice period, contradicting the dominance branch two screens below it.
	if m._alliance_intact(0, 1) or m._alliance_intact(1, 0):
		_fail("engine: a shared victory is still possible after notice was given")

	# An active alliance must be unaffected in every respect (positive control).
	m.alliances = [{"id": "al_1", "player_a": 0, "player_b": 1, "status": "active",
		"terminated_by": -1, "termination_turn": -1, "notice_rounds": 2, "formed_turn": 1}]
	if not (1 in m._get_vision_ally_ids(0)) or not (0 in m._get_vision_ally_ids(1)):
		_fail("engine: an ACTIVE alliance lost shared vision")
	if not m._alliance_intact(0, 1):
		_fail("engine: an ACTIVE alliance no longer qualifies for a shared victory")

	# A dissolved one binds nothing and shares nothing.
	m.alliances = [{"id": "al_1", "player_a": 0, "player_b": 1, "status": "dissolved",
		"terminated_by": 0, "termination_turn": 5, "notice_rounds": 2, "formed_turn": 1}]
	if m._are_allied(0, 1) or not m._get_ally_ids(0).is_empty() \
			or not m._get_vision_ally_ids(0).is_empty() or m._alliance_intact(0, 1):
		_fail("engine: a DISSOLVED alliance still counts")
	m.free()


## Personalised shape over the wire: no player_a/player_b, only partner_id + i_terminated (#56).
func _test_client_shape() -> void:
	# The terminator's own client.
	var t = MainScript.new()
	t.current_player = 0
	t.alliances = t._normalize_alliances(_wire([{"alliance_id": "al_1", "partner_id": 1,
		"status": "terminating", "i_terminated": true, "notice_rounds": 2,
		"termination_turn": 5, "formed_turn": 1}]))
	if not m_has(t._get_ally_ids(0), 1):
		_fail("client/terminator: binding ally list empty during the notice period")
	if m_has(t._get_vision_ally_ids(0), 1):
		_fail("client/terminator: still shares vision after giving notice")
	if not t._are_allied(0, 1):
		_fail("client/terminator: _are_allied() false during the notice period")
	t.free()

	# The partner who was given notice.
	var r = MainScript.new()
	r.current_player = 1
	r.alliances = r._normalize_alliances(_wire([{"alliance_id": "al_1", "partner_id": 0,
		"status": "terminating", "i_terminated": false, "notice_rounds": 2,
		"termination_turn": 5, "formed_turn": 1}]))
	if not m_has(r._get_vision_ally_ids(1), 0):
		_fail("client/receiver: lost shared vision although the OTHER side gave notice")
	r.free()


## The server's own FoW filter has to apply the same asymmetry, or the client's view is decoration.
func _test_serializer() -> void:
	var game = MainScript.new()
	game.server_mode = true
	game.current_turn = 6
	game.alliances = [{"id": "al_1", "player_a": 0, "player_b": 1, "status": "terminating",
		"terminated_by": 0, "termination_turn": 5, "notice_rounds": 2, "formed_turn": 1}]
	game.stations = []
	game.shield_lines = []
	game.shield_activations = []
	game.standing_orders = {}
	game.system_memory = {0: {}, 1: {}}

	# Two stars far enough apart that nothing is visible without the alliance.
	var s0 := StarSystem.new()
	s0.system_id = 0
	s0.owner_id = 0
	s0.position = Vector2(0, 0)
	var s1 := StarSystem.new()
	s1.system_id = 1
	s1.owner_id = 1
	s1.position = Vector2(4000, 0)
	var sys_list: Array[StarSystem] = [s0, s1]
	game.systems = sys_list
	var fleet_list: Array[Fleet] = []
	game.fleets_in_transit = fleet_list

	# p0 gave notice → must no longer receive p1's star.
	var for_terminator: Dictionary = GameStateSerializer.serialize_for_player(game, 0, true)
	if _has_system(for_terminator, 1):
		_fail("serializer: the terminator still receives the partner's star")
	# p1 was given notice → must still receive p0's star.
	var for_receiver: Dictionary = GameStateSerializer.serialize_for_player(game, 1, true)
	if not _has_system(for_receiver, 0):
		_fail("serializer: the side given notice lost sight of the partner's star")
	game.free()


func _has_system(state: Dictionary, sid: int) -> bool:
	for s in state.get("systems", []):
		if int((s as Dictionary).get("system_id", -1)) == sid:
			return true
	return false


## int/float hazard: `in` on an untyped Array is type-strict (#55/#56), so compare deliberately.
func m_has(ids: Array, wanted: int) -> bool:
	for i in ids:
		if int(i) == wanted:
			return true
	return false


func _wire(arr: Array) -> Array:
	return JSON.parse_string(JSON.stringify(arr)) as Array


## AL-71: the diplomacy panel is built from `_personalized_alliances()` / `_personalized_negotiations()`,
## and `alliances` / `alliance_negotiations` are GLOBAL lists — in a game with three AI opponents they
## also hold pacts between two AIs. Neither builder checked membership: it derived a "partner" from the
## other pair's ids and handed the viewer someone else's alliance as their own, with a terminate button
## attached. The positive control is what makes this test worth anything: the viewer's OWN pact, sitting
## in the same list, must still come through.
func _test_personalization() -> void:
	var m = MainScript.new()
	m.current_player = 1
	m.current_turn = 12
	m.alliances = [
		{"id": "al_ai", "player_a": 3, "player_b": 2, "status": "active",   # not mine
			"terminated_by": -1, "termination_turn": -1, "notice_rounds": 5, "formed_turn": 9},
		{"id": "al_mine", "player_a": 1, "player_b": 0, "status": "active",  # mine
			"terminated_by": -1, "termination_turn": -1, "notice_rounds": 3, "formed_turn": 4},
	]
	var mine: Array = m._personalized_alliances()
	if mine.size() != 1:
		_fail("personalization: %d alliance rows for a player who is in exactly ONE (%s)" % [
			mine.size(), mine.map(func(a): return a.get("alliance_id"))])
	elif str(mine[0]["alliance_id"]) != "al_mine":
		_fail("personalization: the panel shows '%s' — someone else's pact" % mine[0]["alliance_id"])
	elif int(mine[0]["partner_id"]) != 0:
		_fail("personalization: own alliance came back with partner %d, expected 0" % mine[0]["partner_id"])

	# A player in NO alliance must get an empty list, not a partner invented from a foreign pair.
	m.current_player = 1
	m.alliances = [{"id": "al_ai", "player_a": 3, "player_b": 2, "status": "active",
		"terminated_by": -1, "termination_turn": -1, "notice_rounds": 5, "formed_turn": 9}]
	if not m._personalized_alliances().is_empty():
		_fail("personalization: an uninvolved player is shown an alliance: %s" % m._personalized_alliances())

	# Same defect, same shape, in the negotiation list.
	var terms := {"notice_rounds": 5, "pay_a_fighters": 0, "pay_a_bombers": 0,
		"pay_b_fighters": 0, "pay_b_bombers": 0}
	m.alliance_negotiations = [
		{"negotiation_id": "neg_ai", "player_a": 2, "player_b": 3, "terms": terms.duplicate(),
			"approved_by": [], "created_turn": 10, "expires_turn": 20, "last_modified_by": 2,
			"pay_a_sources": [], "pay_a_target": -1, "pay_b_sources": [], "pay_b_target": -1},
		{"negotiation_id": "neg_mine", "player_a": 0, "player_b": 1, "terms": terms.duplicate(),
			"approved_by": [], "created_turn": 11, "expires_turn": 21, "last_modified_by": 0,
			"pay_a_sources": [], "pay_a_target": -1, "pay_b_sources": [], "pay_b_target": -1},
	]
	var my_negs: Array = m._personalized_negotiations()
	if my_negs.size() != 1:
		_fail("personalization: %d negotiation rows for a player involved in ONE" % my_negs.size())
	elif str(my_negs[0]["negotiation_id"]) != "neg_mine":
		_fail("personalization: a negotiation between two other players is shown as mine")
	m.free()


func _fail(msg: String) -> void:
	_fails.append(msg)
	print("[notice]   FAIL ", msg)
