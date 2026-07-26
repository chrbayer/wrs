extends SceneTree

## Statistics snapshot test (FUT-48, Stufe 1).
##
## The only serious danger in a statistics screen is that it becomes an intel channel. The game
## publishes exactly ONE omniscient number today — your own dominance, which has to be knowable or
## the rebellion risk cannot be judged. Everything else about an opponent is memory. So the snapshot
## must read `system_memory` and nothing else, and it must distinguish "I have never seen their
## garrison" from "their garrison is empty" — reporting 0 for an unscouted star would read as
## "they have nothing", which is worse than saying nothing at all.
##
## Checks, each with the positive control that makes it meaningful:
##   1. unscouted opponent  -> systems/counts stay unknown, NOT their real strength
##   2. after scouting      -> the observed values appear, stamped with the turn they were seen
##   3. stale intel         -> the old numbers survive and keep their ORIGINAL seen_turn
##   4. full_reveal         -> real values, but only when explicitly asked for (game over /
##                             eliminated viewer), never by default
##   5. own data            -> always exact, garrison and in-transit kept apart
##
## Run:  godot --headless --script res://tools/stats_snapshot_test.gd

const MainScript = preload("res://scripts/main.gd")

var _fails: Array[String] = []


func _init() -> void:
	var g = _board()

	# ── 1. p1 has never scouted p0. Nothing real about p0 may show up.
	var blind: Dictionary = g._build_stats_snapshot(1)
	var row: Dictionary = _row(blind, 0)
	if row.is_empty():
		_fail("opponent p0 missing from the snapshot entirely")
	else:
		if row["counts_known"]:
			_fail("unscouted opponent reported as known")
		if row["fighters"] != 0 or row["systems"] != 0:
			_fail("unscouted opponent leaked strength: %d systems, %d F" % [row["systems"], row["fighters"]])

	# ── 2. p1 scouts p0's star in turn 4: the observed values appear, stamped.
	g.system_memory[1][0] = {"owner_id": 0, "fighter_count": 30, "bomber_count": 4,
		"battery_count": 2, "has_batteries": true, "seen_turn": 4}
	var seen: Dictionary = _row(g._build_stats_snapshot(1), 0)
	if not seen["counts_known"]:
		_fail("scouted opponent still reported as unknown")
	if seen["fighters"] != 30 or seen["bombers"] != 4 or seen["systems"] != 1:
		_fail("scouted values wrong: %d sys, %d F, %d B" % [seen["systems"], seen["fighters"], seen["bombers"]])
	if seen["seen_turn"] != 4:
		_fail("seen_turn is %d, expected the turn it was observed (4)" % seen["seen_turn"])

	# ── 3. The star has since grown to 99 fighters. p1 must still see the OLD number and the OLD
	#      turn — anything else would let the screen refresh intel the player never gathered.
	g.systems[0].fighter_count = 99
	g.current_turn = 20
	var stale: Dictionary = _row(g._build_stats_snapshot(1), 0)
	if stale["fighters"] != 30:
		_fail("stale intel silently refreshed to %d — the screen sees more than the player" % stale["fighters"])
	if stale["seen_turn"] != 4:
		_fail("stale intel re-stamped to turn %d, hiding its age" % stale["seen_turn"])

	# ── 4. full_reveal is the ONE way to the real values, and it must be asked for explicitly.
	var revealed: Dictionary = _row(g._build_stats_snapshot(1, true), 0)
	if revealed["fighters"] != 99:
		_fail("full_reveal did not expose the real strength (got %d, expected 99)" % revealed["fighters"])
	var still_blind: Dictionary = _row(g._build_stats_snapshot(1), 0)
	if still_blind["fighters"] != 30:
		_fail("the default snapshot changed after a full_reveal call — reveal must not be sticky")

	# ── 5. Own data is exact, and garrison is kept apart from what is in transit.
	var mine: Dictionary = g._build_stats_snapshot(0)
	# 99 and not 106: the 7 fighters in transit must NOT be counted into the garrison.
	if mine["own"]["fighters"] != 99 or mine["own"]["systems"] != 1:
		_fail("own garrison wrong: %d sys, %d F" % [mine["own"]["systems"], mine["own"]["fighters"]])
	if mine["transit"]["fighters"] != 7 or mine["transit"]["fleets"] != 1:
		_fail("in-transit wrong: %d fleets, %d F" % [mine["transit"]["fleets"], mine["transit"]["fighters"]])
	# Victory share: p0 owns 1 of 2 stars, production 3 of 8 total.
	var vic: Dictionary = mine["victory"]
	if absf(float(vic["share"]) - 3.0 / 8.0) > 0.001:
		_fail("victory share is %.3f, expected 0.375" % vic["share"])
	if absf(float(vic["threshold"]) - 0.60) > 0.001:
		_fail("dom60 threshold not reported as 0.60")

	# ── 6. Rendering: both languages, and the unknown case must SAY unknown rather than print 0.
	var g2 = _board()   # a second board where p1 has scouted nothing
	for lang in ["de", "en"]:
		UiStrings.lang = lang
		g.ui_language = lang
		g2.ui_language = lang
		# An unscouted opponent must SAY so. Substring-matching digits would be useless here
		# ("0 F" is a substring of "30 F"), so assert the phrase the renderer is supposed to use.
		var blind_txt: String = g2._build_stats_text(g2._build_stats_snapshot(1), "opponents")
		if not (UiStrings.t("stats_unknown") in blind_txt):
			_fail("%s: unscouted opponent not reported as unknown: %s" % [lang, blind_txt.strip_edges()])
		if UiStrings.t("stats_known_forces") % "-" in blind_txt:
			_fail("%s: unscouted opponent rendered with a force line anyway" % lang)
		var known_txt: String = g._build_stats_text(g._build_stats_snapshot(0), "opponents")
		var eco: String = g._build_stats_text(g._build_stats_snapshot(0), "economy")
		var vic_txt: String = g._build_stats_text(g._build_stats_snapshot(0), "victory")
		for t in [known_txt, eco, vic_txt]:
			if t.strip_edges().is_empty():
				_fail("%s: a chapter rendered empty" % lang)
		if not ("99 F" in eco):
			_fail("%s: own garrison missing from the economy chapter" % lang)
		if "106" in eco:
			_fail("%s: in-transit ships were folded into the garrison" % lang)
	# The age of stale intel must be visible, not just the number.
	UiStrings.lang = "en"
	g.ui_language = "en"
	var stale_txt: String = g._build_stats_text(g._build_stats_snapshot(1), "opponents")
	if not ("turn 4" in stale_txt and "16 turns ago" in stale_txt):
		_fail("stale intel does not show its age: %s" % stale_txt.replace("\n", " | "))

	# ── 7. History: idempotent per (player, turn), and gaps must be reported as gaps.
	UiStrings.lang = "en"
	g.ui_language = "en"
	g.server_mode = false          # the recorder is a client-side path
	g.game_started = true
	g.current_player = 0
	g.current_turn = 1
	g._record_stats_history()
	g._record_stats_history()      # same round again — must not add a second point
	g._record_stats_history()
	if g._stats_history[0].size() != 1:
		_fail("recording the same round repeatedly produced %d points" % g._stats_history[0].size())
	g.current_turn = 2
	g._record_stats_history()
	g.current_turn = 6             # rounds 3-5 missed (reconnect / AI takeover)
	g._record_stats_history()
	if g._stats_history[0].size() != 3:
		_fail("expected 3 recorded points, got %d" % g._stats_history[0].size())
	var hist_txt: String = g._build_stats_text(g._build_stats_snapshot(0), "history")
	if not ("gap" in hist_txt):
		_fail("a 3-round gap is not reported: %s" % hist_txt.strip_edges())
	# The series must stay per player — player 1's curve is not player 0's.
	if g._stats_history.has(1) and not (g._stats_history[1] as Array).is_empty():
		_fail("history leaked into another player's series")
	# And it must survive a JSON round-trip with `turn` still an int, or the gap check breaks.
	var wire = JSON.parse_string(JSON.stringify(
		GameStateSerializer._serialize_stats_history(g._stats_history)))
	var back: Dictionary = GameStateSerializer._deserialize_stats_history(wire)
	if not back.has(0) or (back[0] as Array).size() != 3:
		_fail("history did not survive the save round-trip")
	elif typeof((back[0] as Array)[0]["turn"]) != TYPE_INT:
		_fail("turn came back as %s, not int — gap detection would break" % \
			type_string(typeof((back[0] as Array)[0]["turn"])))

	g.free()
	g2.free()
	var ok := _fails.is_empty()
	print("[stats] RESULT %s — memory-only snapshot, unknown stays unknown, history keeps its gaps%s" % [
		"PASS" if ok else "FAIL", "" if ok else " (%d check(s) failed)" % _fails.size()])
	quit(0 if ok else 1)


## Two stars, one each; p0 also has a fleet in transit. p1 knows nothing about p0 to begin with.
func _board():
	var g = MainScript.new()
	g.server_mode = true
	g.current_turn = 10
	g.player_count = 2
	g.game_victory_condition = "dom60"
	g.game_allied_victory = false
	g.alliances = []
	g.stations = []
	g.shield_lines = []
	g.system_memory = {0: {}, 1: {}}

	var s0 := StarSystem.new()
	s0.system_id = 0
	s0.owner_id = 0
	s0.position = Vector2(0, 0)
	s0.fighter_count = 30
	s0.bomber_count = 4
	s0.battery_count = 2
	s0.production_rate = 3
	var s1 := StarSystem.new()
	s1.system_id = 1
	s1.owner_id = 1
	s1.position = Vector2(3000, 0)
	s1.fighter_count = 12
	s1.production_rate = 5
	var sys_list: Array[StarSystem] = [s0, s1]
	g.systems = sys_list

	var f := Fleet.new(0, 7, 0, 1, 0, 3000.0)
	var fleet_list: Array[Fleet] = [f]
	g.fleets_in_transit = fleet_list

	var p0 := Player.new(0, "P0")
	var p1 := Player.new(1, "P1")
	var plist: Array[Player] = [p0, p1]
	g.players = plist
	return g


func _row(snapshot: Dictionary, pid: int) -> Dictionary:
	for r in snapshot.get("opponents", []):
		if int((r as Dictionary)["player_id"]) == pid:
			return r
	return {}


func _fail(msg: String) -> void:
	_fails.append(msg)
	print("[stats]   FAIL ", msg)
