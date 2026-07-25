extends SceneTree

## Regression test for a JSON float/int hazard in main.gd's client-side alliance ingestion,
## found 2026-07-24: allied fleets silently never rendered as arrows in MP (#55 shipped, but the
## feature never fired). Root cause: JSON.parse_string turns every number into a float, so after
## the WebSocket round-trip alliances[i]["player_b"] etc. came back as float — and _get_ally_ids()
## appended those floats straight into its result. `fleet.owner_id in ally_ids` (fleet.owner_id is
## typed int) then silently returns false for a numerically-equal int/float pair, even though `==`
## comparisons on the same values still work fine (masking the bug). Same class of hazard already
## fixed once on the server side (game_session.gd's _normalized_neg()/resume_from_save()) — this
## covers the client-side ingestion points main.gd normalizes with _normalize_alliances() /
## _normalize_negotiations() (state.get("alliances"/"negotiations") in the MP apply path, and
## migrated.get(...) in load_game()).
##
## Exercises the normalization functions exactly as main.gd's MP state-apply path does, without
## needing the full running scene (they only touch instance Arrays/Dictionaries, no scene tree).
##
## #56 (2026-07-25) — the fix above was necessary but not sufficient, and this test originally
## missed it because it only ever fed the ENGINE alliance shape. What an MP client actually
## receives is the PERSONALISED shape from game_session._alliances_for(): {alliance_id,
## partner_id, …} with no player_a/player_b at all. _get_ally_ids() read only player_a/player_b,
## so it returned [] on every MP client and allied fleets stayed invisible even with correct
## int typing. Part 2 below therefore drives the REAL _alliances_for() rather than a hand-written
## copy of its output, so a future change to that shape breaks this test instead of the game.

const MainScript = preload("res://scripts/main.gd")


func _init() -> void:
	var ok_a := _test_engine_shape()
	var ok_b := _test_personalised_shape()
	quit(0 if (ok_a and ok_b) else 1)


## Part 1 — engine shape (SP, hotseat, savegames, server-side game copy): player_a / player_b.
func _test_engine_shape() -> bool:
	var m = MainScript.new()

	# Simulate what a WebSocket client actually receives: JSON.parse_string turns every number
	# into a float, regardless of what the server originally sent (int).
	var raw = JSON.parse_string(JSON.stringify({
		"alliances": [{"id": "al_1", "player_a": 0, "player_b": 1, "formed_turn": 3,
			"notice_rounds": 2, "status": "active", "terminated_by": -1, "termination_turn": -1}],
		"negotiations": [{"negotiation_id": "neg_1", "player_a": 0, "player_b": 1,
			"created_turn": 1, "expires_turn": 5, "approved_by": [0]}],
	}))
	m.alliances = m._normalize_alliances(raw["alliances"])
	m.alliance_negotiations = m._normalize_negotiations(raw["negotiations"])

	var ok := true
	var detail := ""

	var ally_ids := m._get_ally_ids(0)
	if not (1 in ally_ids):
		ok = false
		detail += "1 not in _get_ally_ids(0)=%s (float/int hazard not fixed); " % [ally_ids]
	if typeof(m.alliances[0]["player_a"]) != TYPE_INT:
		ok = false
		detail += "alliances[0].player_a is not int after normalization; "
	if not (0 in m.alliance_negotiations[0]["approved_by"]):
		ok = false
		detail += "0 not in negotiations[0].approved_by=%s; " % [m.alliance_negotiations[0]["approved_by"]]

	print("[alhaz] RESULT %s — engine-shape alliances (JSON float/int hazard) — %s" % [
		"PASS" if ok else "FAIL", detail if detail != "" else "ally_ids/int coercion correct"])

	m.free()
	return ok


## Part 2 — personalised shape, exactly as an MP client gets it: run the server's real
## _alliances_for() over an engine-shape list, push the result through JSON like the wire does,
## then ingest it the way main.gd's state-apply path does.
func _test_personalised_shape() -> bool:
	var srv = MainScript.new()          # stands in for the server's game copy (_game)
	srv.alliances = [{"id": "al_1", "player_a": 0, "player_b": 1, "formed_turn": 3,
		"notice_rounds": 2, "status": "active", "terminated_by": -1, "termination_turn": -1}]
	var session := GameSession.new()
	session._game = srv
	var for_p1: Array = session._alliances_for(1)   # p1's own view: partner is p0

	var wire = JSON.parse_string(JSON.stringify({"alliances": for_p1}))

	var c = MainScript.new()            # the client
	c.current_player = 1
	c.alliances = c._normalize_alliances(wire["alliances"])

	var ok := true
	var detail := ""

	if for_p1.is_empty():
		ok = false
		detail += "_alliances_for(1) returned nothing; "
	var ally_ids := c._get_ally_ids(1)
	if not (0 in ally_ids):
		ok = false
		detail += "0 not in _get_ally_ids(1)=%s — the MP alliance shape is not understood; " % [ally_ids]
	# The concrete consumer that made this visible: an allied fleet must pass #55's arrow filter.
	var allied_fleet := Fleet.new(0, 10, 0, 1, 0, 100.0)
	if not (allied_fleet.owner_id in c._get_ally_ids(c.current_player)):
		ok = false
		detail += "allied fleet owner not matched by the arrow filter; "
	if not c._are_allied(1, 0) or not c._are_allied(0, 1):
		ok = false
		detail += "_are_allied() false for the MP alliance shape; "
	# An unrelated player must NOT come out allied (guards against a blanket 'everyone is an ally').
	if c._are_allied(1, 2) or (2 in ally_ids):
		ok = false
		detail += "unrelated player 2 reported as an ally; "

	print("[alhaz] RESULT %s — personalised MP alliance shape (partner_id) — %s" % [
		"PASS" if ok else "FAIL", detail if detail != "" else "ally_ids/_are_allied correct over the wire"])

	session.free()
	srv.free()
	c.free()
	return ok
