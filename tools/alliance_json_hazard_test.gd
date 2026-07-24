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

const MainScript = preload("res://scripts/main.gd")


func _init() -> void:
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

	print("[alhaz] RESULT %s — alliance/negotiation JSON float/int hazard — %s" % [
		"PASS" if ok else "FAIL", detail if detail != "" else "ally_ids/int coercion correct"])

	m.free()
	quit(0 if ok else 1)
