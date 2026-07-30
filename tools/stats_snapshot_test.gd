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

	# ── 8. Losses/kills attribution (§4.4). The reports carry the numbers; nothing summed them.
	g._stats_combat.clear()
	g._stats_combat_done.clear()
	g.current_turn = 7
	# I attacked p1 and lost 3 F while killing 5 F / 2 B.
	var as_attacker := {"attacker_id": 0, "defender_id": 1,
		"attacker_fighter_losses": 3, "attacker_bomber_losses": 0,
		"defender_fighter_losses": 5, "defender_bomber_losses": 2}
	# The same battle as seen by p1: identical dict, opposite roles.
	g._accumulate_combat_stats(0, [as_attacker], 7)
	var t0: Dictionary = g._stats_combat[0]
	if t0["losses_f"] != 3 or t0["kills_f"] != 5 or t0["kills_b"] != 2:
		_fail("attacker attribution wrong: %s" % t0)
	g._accumulate_combat_stats(1, [as_attacker], 7)
	var t1: Dictionary = g._stats_combat[1]
	if t1["losses_f"] != 5 or t1["losses_b"] != 2 or t1["kills_f"] != 3:
		_fail("defender attribution wrong (same report, other side): %s" % t1)

	# Same turn again must not double-count.
	g._accumulate_combat_stats(0, [as_attacker], 7)
	if g._stats_combat[0]["losses_f"] != 3:
		_fail("the same round was counted twice: %s" % g._stats_combat[0])

	# Allied attack (AL-57): the group lost 10 F, but only 4 of them were mine. Using the group
	# total here would credit me with my ally's dead.
	g.current_turn = 8
	var allied := {"attacker_id": 0, "defender_id": 2,
		"attacker_fighter_losses": 10, "attacker_bomber_losses": 0,
		"defender_fighter_losses": 1, "defender_bomber_losses": 0,
		"combined_attackers": [
			{"player_id": 0, "fighter_losses": 4, "bomber_losses": 0},
			{"player_id": 1, "fighter_losses": 6, "bomber_losses": 0}]}
	g._accumulate_combat_stats(0, [allied], 8)
	if g._stats_combat[0]["losses_f"] != 3 + 4:
		_fail("allied share ignored — got %d, expected 7" % g._stats_combat[0]["losses_f"])

	# A pure-loss report (fleet arrived at a destroyed station) counts as losses, never as kills.
	g.current_turn = 9
	g._accumulate_combat_stats(0, [{"is_station_loss": true, "lost_fighters": 6, "lost_bombers": 1}], 9)
	if g._stats_combat[0]["losses_f"] != 13 or g._stats_combat[0]["kills_f"] != 5 + 1:
		_fail("station-loss report mis-attributed: %s" % g._stats_combat[0])

	# A battle I was not part of must contribute nothing, even if the report reaches me.
	g.current_turn = 10
	var before: Dictionary = (g._stats_combat[0] as Dictionary).duplicate()
	g._accumulate_combat_stats(0, [{"attacker_id": 1, "defender_id": 2,
		"attacker_fighter_losses": 9, "defender_fighter_losses": 9}], 10)
	if g._stats_combat[0] != before:
		_fail("a battle between two other players was counted: %s" % g._stats_combat[0])

	# ── 9. A station battle must count. Its report historically carried no *_id fields, which made
	#      every station fight tally as ZERO — a whole class of battle missing from the balance.
	#      Driven through the REAL producer (StationController), not a hand-written dict: a fixture
	#      would only prove that the accumulator can read ids, not that the report still has them.
	g.current_turn = 11
	var station := {
		"id": 0, "name": "S-1", "position": Vector2(500, 0), "owner_id": 1, "operative": true,
		"build_progress": 3, "material": 0, "fighter_count": 8, "bomber_count": 0,
		"battery_count": 0, "carrier_count": 0, "building_battery": false,
		"battery_build_progress": 0, "battery_material": 0, "building_carrier": false,
		"carrier_build_progress": 0, "carrier_material": 0, "discovered_by": [1], "node": null,
	}
	g.stations = [station]
	var attacker := Fleet.new(0, 40, 0, 1, 10, 100.0)   # overwhelming, so the station falls
	StationController.process_station_fleet_arrivals(g, {0: [attacker]})
	var st_reports: Array = g.pending_combat_reports.get(0, [])
	if st_reports.is_empty():
		_fail("the station battle produced no report for the attacker at all")
	else:
		var rep: Dictionary = st_reports[-1]
		if not (rep.has("attacker_id") and rep.has("defender_id")):
			_fail("the station report carries no attacker_id/defender_id — losses cannot be attributed")
		var before_st: int = int(g._stats_combat[0]["kills_f"])
		g._accumulate_combat_stats(0, st_reports, 11)
		if int(g._stats_combat[0]["kills_f"]) <= before_st:
			_fail("station battle counted nothing: %s" % g._stats_combat[0])
	g.pending_combat_reports.clear()
	g.stations = []

	# Taking a station destroys it and the attacker's survivors go down with it (SS-38) — those are
	# losses no *_losses field covers.
	g.current_turn = 12
	var lost_before: int = int(g._stats_combat[0]["losses_f"])
	g._accumulate_combat_stats(0, [{"system_id": -1, "attacker_id": 0, "defender_id": 1,
		"attacker_fighter_losses": 1, "defender_fighter_losses": 0,
		"survivors_lost_fighters": 5, "survivors_lost_bombers": 2}], 12)
	if int(g._stats_combat[0]["losses_f"]) != lost_before + 1 + 5:
		_fail("survivors lost with the destroyed station not counted: %s" % g._stats_combat[0])

	# Carriers are reported separately and always belong to the defender; an intercepted carrier
	# also takes its cargo down, and that cargo never appears in defender_*_losses.
	g.current_turn = 13
	var kills_before_carrier: int = int(g._stats_combat[0]["kills_f"])
	g._accumulate_combat_stats(0, [{"attacker_id": 0, "defender_id": 1,
		"attacker_fighter_losses": 0, "defender_fighter_losses": 3,
		"carrier_killed": true, "carriers_destroyed": 1,
		"carrier_cargo_f": 10, "carrier_cargo_b": 4}], 13)
	var kc: Dictionary = g._stats_combat[0]
	if int(kc["kills_c"]) != 1:
		_fail("destroyed carrier not counted: %s" % kc)
	if int(kc["kills_f"]) != kills_before_carrier + 3 + 10:
		_fail("carrier cargo not counted as kills: %s" % kc)

	# ── 10. #61: a fleet wiped out by a shield line used to vanish without a word. Driven through
	#       the REAL _apply_shield_attrition(), so the test breaks if the report is dropped again.
	var g3 = _board()
	g3.server_mode = false   # the accumulator is a client-side path; the REPORT is made server-side
	g3.current_turn = 14
	# Two heavily-fortified enemy stars form a line across the middle; p0's fleet flies through it.
	var a := StarSystem.new()
	a.system_id = 10
	a.owner_id = 1
	a.position = Vector2(500, -70)   # 140px apart: within MAX_SYSTEM_DISTANCE, so the line has bite
	a.battery_count = 5
	var b := StarSystem.new()
	b.system_id = 11
	b.owner_id = 1
	b.position = Vector2(500, 70)
	b.battery_count = 5
	var s_list: Array[StarSystem] = [g3.systems[0], g3.systems[1], a, b]
	g3.systems = s_list
	g3.shield_lines = [{"system_a": 10, "system_b": 11, "owner_id": 1}]
	var crosser := Fleet.new(0, 20, 0, 1, 14, 3000.0)   # star 0 (x=0) -> star 1 (x=3000)
	g3._apply_shield_attrition(crosser)
	var sl_reports: Array = g3.pending_combat_reports.get(0, [])
	if sl_reports.is_empty():
		_fail("shield attrition produced no report — the fleet still dies silently")
	else:
		var sr: Dictionary = sl_reports[-1]
		if not sr.get("is_shield_loss", false):
			_fail("the report is not marked as a shield loss: %s" % sr)
		if int(sr.get("lost_fighters", 0)) <= 0:
			_fail("the shield report claims no losses although the fleet was hit: %s" % sr)
		if int(sr.get("fleet_owner_id", -1)) != 0:
			_fail("shield report not attributed to the fleet owner: %s" % sr)
		# Vector2 does not survive the MP JSON hop — the position must be scalar.
		if not (sr.has("report_pos_x") and sr.has("report_pos_y")):
			_fail("shield report has no scalar position; it would not survive multiplayer")
		# And it must land in the balance as a pure loss, never as a kill.
		g3._accumulate_combat_stats(0, sl_reports, 14)
		var st: Dictionary = g3._stats_combat[0]
		if int(st["losses_f"]) != int(sr["lost_fighters"]):
			_fail("shield losses not counted: %s" % st)
		if int(st["kills_f"]) != 0 or int(st["kills_b"]) != 0:
			_fail("shield losses were credited as kills: %s" % st)
		# It renders in both languages, names the shield owner, and says the fleet is gone rather
		# than printing a zero survivor count (the #58 lesson applied up front).
		for lang in ["de", "en"]:
			UiStrings.lang = lang
			g3.ui_language = lang
			var txt: String = g3._build_shield_loss_text(sr)
			if txt.strip_edges().is_empty():
				_fail("%s: shield report renders empty" % lang)
			if not (str(sr.get("shield_owner_name", "")) in txt):
				_fail("%s: shield report does not name whose line it was: %s" % [lang, txt])
			if bool(sr.get("fleet_destroyed", false)):
				if not (UiStrings.t("cr_shield_destroyed") in txt):
					_fail("%s: a wiped-out fleet is not reported as destroyed: %s" % [lang, txt])
				# Assert the PHRASE, never digits: "0 F" is a substring of "20 F" and would
				# fire on a perfectly correct loss line.
				var through_prefix: String = UiStrings.t("cr_shield_through").split("%")[0]
				if not through_prefix.is_empty() and through_prefix in txt:
					_fail("%s: a destroyed fleet still reports survivors getting through: %s" % [lang, txt])
	# ── 11. Symmetry: the shield's owner is told too, and both sides hear about a crossing that
	#       cost nothing. Same real producer.
	var sl_owner_reports: Array = g3.pending_combat_reports.get(1, [])
	if sl_owner_reports.is_empty():
		_fail("the shield owner was not told their line intercepted anything")
	else:
		var xr: Dictionary = sl_owner_reports[-1]
		if not xr.get("is_shield_crossing", false):
			_fail("the owner's report is not a shield crossing: %s" % xr)
		if int(xr.get("killed_fighters", 0)) != int(sl_reports[-1].get("lost_fighters", 0)):
			_fail("the two sides disagree about the damage: %s vs %s" % [xr, sl_reports[-1]])
		# The owner learns THAT something crossed, not WHERE it was going — a line detects a
		# crossing, not a flight plan.
		if xr.has("system_name") and str(xr["system_name"]) != "":
			_fail("the shield owner is told the crosser's destination: %s" % xr)
		# It lands as kills, and never as losses.
		g3._accumulate_combat_stats(1, sl_owner_reports, 14)
		var ot: Dictionary = g3._stats_combat[1]
		if int(ot["kills_f"]) != int(xr["killed_fighters"]) or int(ot["losses_f"]) != 0:
			_fail("shield kills not credited to the line owner: %s" % ot)

	# A crossing with NO losses must still reach both sides.
	var g4 = _board()
	g4.server_mode = false
	g4.current_turn = 15
	var wa := StarSystem.new()
	wa.system_id = 10
	wa.owner_id = 1
	wa.position = Vector2(500, -110)
	wa.battery_count = 1            # weak line: it stings at most, it does not stop anything
	var wb := StarSystem.new()
	wb.system_id = 11
	wb.owner_id = 1
	wb.position = Vector2(500, 110)
	wb.battery_count = 1
	var w_list: Array[StarSystem] = [g4.systems[0], g4.systems[1], wa, wb]
	g4.systems = w_list
	g4.shield_lines = [{"system_a": 10, "system_b": 11, "owner_id": 1}]
	var lucky := Fleet.new(0, 3, 0, 1, 15, 3000.0)
	g4._apply_shield_attrition(lucky)
	var v_rep: Array = g4.pending_combat_reports.get(0, [])
	var o_rep: Array = g4.pending_combat_reports.get(1, [])
	if v_rep.is_empty() or o_rep.is_empty():
		_fail("a lossless crossing told nobody (crosser %d reports, owner %d)" % [v_rep.size(), o_rep.size()])
	elif int(v_rep[-1].get("lost_fighters", 0)) != 0:
		_fail("the 'lossless' setup did lose ships — the test proves nothing: %s" % v_rep[-1])
	else:
		UiStrings.lang = "en"
		g4.ui_language = "en"
		var vt: String = g4._build_shield_loss_text(v_rep[-1])
		var ot2: String = g4._build_shield_crossing_text(o_rep[-1])
		if not (UiStrings.t("cr_shield_unscathed").split("%")[0] in vt):
			_fail("lossless crossing not reported as unscathed to the crosser: %s" % vt)
		if not (UiStrings.t("cr_shield_x_none") in ot2):
			_fail("lossless crossing not reported as a failure to the line owner: %s" % ot2)
	# ── 12. Intercept fleets. EF-20 expends them whatever the outcome, so an interceptor that WINS
	#       still loses everything — but attacker_*_losses only covers the fight. Those survivors
	#       used to vanish uncounted.
	g4._stats_combat.clear()
	g4._stats_combat_done.clear()
	g4.current_turn = 16
	var won_intercept := {"is_intercept_report": true, "intercept_owner_id": 0,
		"attacker_id": 0, "defender_id": 1,
		"attacker_fighters": 20, "attacker_bombers": 0,
		"attacker_fighter_losses": 12, "attacker_bomber_losses": 0,
		"defender_fighter_losses": 9, "defender_bomber_losses": 0,
		"survivors_lost_fighters": 8, "survivors_lost_bombers": 0}
	g4._accumulate_combat_stats(0, [won_intercept], 16)
	var it: Dictionary = g4._stats_combat[0]
	if int(it["losses_f"]) != 20:
		_fail("a won intercept lost %d of 20 fighters on the books — the fleet is expended whole" % it["losses_f"])
	if int(it["kills_f"]) != 9:
		_fail("intercept kills wrong: %s" % it)
	# The intercepted player books the mirror image, and never the interceptor's expended fleet.
	g4._accumulate_combat_stats(1, [won_intercept], 16)
	var dt: Dictionary = g4._stats_combat[1]
	if int(dt["losses_f"]) != 9 or int(dt["kills_f"]) != 12:
		_fail("the intercepted side booked the wrong numbers: %s" % dt)
	if int(dt["losses_f"]) > 9:
		_fail("the interceptor's expended survivors were charged to the intercepted player: %s" % dt)
	# An intercept that found nothing is a total loss and no kill at all.
	g4.current_turn = 17
	g4._accumulate_combat_stats(0, [{"is_no_contact": true, "intercept_owner_id": 0,
		"attacker_fighters": 7, "attacker_bombers": 2}], 17)
	if int(g4._stats_combat[0]["losses_f"]) != 27 or int(g4._stats_combat[0]["kills_f"]) != 9:
		_fail("no-contact intercept mis-booked: %s" % g4._stats_combat[0])
	# Wording: an expended intercept fleet must not be described as lost with a station.
	UiStrings.lang = "de"
	g4.ui_language = "de"
	if UiStrings.t("cr_lost_with_intercept") == UiStrings.t("cr_lost_with_station"):
		_fail("intercept and station survivors share one wording")

	g4.free()
	g3.free()

	# ── 13. Stage 3: the server-side reveal. This is an exception carved into the function whose
	#       entire job is to filter, so the POSITIVE CONTROL is the real test — a still-living
	#       player in the same game must NOT get the revealed state. Without it this only proves
	#       that something arrives.
	var g5 = _board()
	g5.server_mode = true
	g5.current_turn = 20
	g5.standing_orders = {0: [{"source_id": 0, "target_id": 1}], 1: [{"source_id": 1, "target_id": 0}]}
	g5.system_memory = {0: {}, 1: {}}
	# p0 has nothing left: no systems, no fleets, no stations.
	g5.systems[0].owner_id = 1
	var no_fleets: Array[Fleet] = []
	g5.fleets_in_transit = no_fleets
	g5.players[0].is_eliminated = true

	var dead_view: Dictionary = GameStateSerializer.serialize_for_player(g5, 0, true)
	var live_view: Dictionary = GameStateSerializer.serialize_for_player(g5, 1, true)
	if not bool(dead_view.get("full_reveal", false)):
		_fail("an eliminated player did not get the revealed state")
	if bool(live_view.get("full_reveal", false)):
		_fail("a LIVING player got the revealed state — the exception is too wide")
	if int((dead_view.get("systems", []) as Array).size()) != g5.systems.size():
		_fail("the reveal does not contain the whole map: %d of %d systems" % [
			(dead_view.get("systems", []) as Array).size(), g5.systems.size()])
	# "The fog lifts" means the map — not everything the server holds.
	var so: Dictionary = dead_view.get("standing_orders", {})
	if so.has("1"):
		_fail("the reveal leaks a living player's standing orders")
	var mem: Dictionary = dead_view.get("system_memory", {})
	if mem.has("1"):
		_fail("the reveal leaks a living player's fog-of-war memory")
	for pd in dead_view.get("players", []):
		if int((pd as Dictionary).get("id", -1)) != 0 \
				and int((pd as Dictionary).get("ai_tactic", -1)) != int(Player.AiTactic.NONE):
			_fail("the reveal leaks another player's AI tactic")
	if dead_view.has("stats_history") or dead_view.has("stats_combat"):
		_fail("the reveal ships the server's own statistics series, overwriting the client's")

	# And at game over everyone gets it, winner and loser alike.
	g5.players[0].is_eliminated = false
	if bool(GameStateSerializer.serialize_for_player(g5, 1, true).get("full_reveal", false)):
		_fail("still revealing although nobody is eliminated and the game runs")
	g5.game_ended = true
	if not bool(GameStateSerializer.serialize_for_player(g5, 1, true).get("full_reveal", false)):
		_fail("the fog did not lift after the game ended")
	g5.free()

	# ── 12b. SC-22: the exchange-rate curve. Two halves: the counters must be present in EVERY
	#        recorded entry (a real save had 3 of 10 rounds without them — the rounds nobody fought,
	#        which never get patched — and the chart reads them straight), and the derived rate has
	#        to survive the cases a division cannot: nothing fought yet, and no losses at all.
	var g12 = _board()
	g12.server_mode = false
	g12.game_started = true
	g12.current_player = 0
	g12._stats_history.clear()
	g12._stats_combat.clear()
	g12._stats_combat_done.clear()
	g12.current_turn = 1
	g12._record_stats_history()                     # round 1: nobody has fought yet
	g12.current_turn = 2
	g12._accumulate_combat_stats(0, [{"attacker_id": 0, "defender_id": 1,
		"attacker_fighter_losses": 10, "defender_fighter_losses": 20}], 2)
	g12._record_stats_history()                     # round 2: recorded AFTER the reports
	g12.current_turn = 3
	g12._record_stats_history()                     # round 3: no battles at all — the hole case
	for e in g12._stats_history[0]:
		for k in ["losses_f", "kills_f", "losses_c", "kills_c"]:
			if not (e as Dictionary).has(k):
				_fail("history entry for turn %d has no '%s' — the chart would read a missing key"
					% [int(e["turn"]), k])
	var r1: float = g12._stats_entry_ratio(g12._stats_history[0][0])
	var r2: float = g12._stats_entry_ratio(g12._stats_history[0][1])
	var r3: float = g12._stats_entry_ratio(g12._stats_history[0][2])
	if r1 >= 0.0:
		_fail("a round before the first battle reports a rate of %.2f instead of 'none'" % r1)
	if absf(r2 - 2.0) > 0.001:
		_fail("cumulative rate wrong: %.2f, expected 20/10 = 2.00" % r2)
	if absf(r3 - 2.0) > 0.001:
		_fail("a round without battles lost the running rate (%.2f) — it must carry forward" % r3)
	# Kills without a single own loss is unbounded, and says so — it is an OPENING transient: from
	# the first own loss on, a cumulative rate can never be unbounded again.
	if not is_inf(g12._stats_entry_ratio({"kills_f": 9, "losses_f": 0})):
		_fail("a lossless record is not reported as unbounded: %.2f"
			% g12._stats_entry_ratio({"kills_f": 9, "losses_f": 0}))
	if is_inf(g12._stats_entry_ratio({"kills_f": 9, "losses_f": 1})):
		_fail("the rate stayed unbounded after the first own loss")
	# And a genuinely good rate must be reported as it is. Clamping it to a display ceiling would
	# understate exactly what the chart exists to show.
	if absf(g12._stats_entry_ratio({"kills_f": 50, "losses_f": 10}) - 5.0) > 0.001:
		_fail("a 5:1 rate was not returned as 5.0 but as %.2f"
			% g12._stats_entry_ratio({"kills_f": 50, "losses_f": 10}))
	if g12._stats_entry_ratio({}) >= 0.0:
		_fail("an empty entry produces a rate instead of 'none'")
	# Carriers count on both sides of the fraction (they are ships that were lost).
	if absf(g12._stats_entry_ratio({"kills_f": 1, "kills_c": 1, "losses_f": 1}) - 2.0) > 0.001:
		_fail("carrier kills are missing from the rate")
	# A series recorded before the seeding (a real save had holes in 3 of 10 rounds) is repaired on
	# load by carrying the totals forward. That is exact, not a guess: an entry lacks them precisely
	# when no report arrived that round, i.e. when the tally did not move. The positive control is
	# that a value which IS present must win over the carried one.
	var g13 = _board()
	g13._restore_stats_from_state({"stats_history": {"0": [
		{"turn": 1, "losses_f": 10, "kills_f": 20},
		{"turn": 2},                                    # no battles — must inherit 10/20
		{"turn": 3, "losses_f": 15, "kills_f": 45},
		{"turn": 4},
	]}})
	var rep: Array = g13._stats_history[0]
	if int(rep[1].get("kills_f", -1)) != 20 or int(rep[1].get("losses_f", -1)) != 10:
		_fail("a hole in an old series was not filled from the previous round: %s" % rep[1])
	if int(rep[2]["kills_f"]) != 45:
		_fail("the repair overwrote a value the entry actually had: %s" % rep[2])
	if int(rep[3].get("kills_f", -1)) != 45:
		_fail("the repair does not carry the LATEST value forward: %s" % rep[3])
	if absf(g13._stats_entry_ratio(rep[1]) - 2.0) > 0.001:
		_fail("the repaired round still has no rate: %.2f" % g13._stats_entry_ratio(rep[1]))
	g13.free()

	# The chapter text must explain the second meaning of a break in that chart.
	for lang in ["de", "en"]:
		UiStrings.lang = lang
		g12.ui_language = lang
		var htxt: String = g12._build_stats_text(g12._build_stats_snapshot(0), "history")
		if UiStrings.t("stats_history_ratio_note").split("%")[0].strip_edges() not in htxt:
			_fail("%s: the history chapter does not explain the rate curve: %s" % [lang, htxt])
	g12.free()

	# ── 12b2. SC-22a: the chart heading carries the CURRENT value. Without it the only number on a
	#         mini-chart was the scale maximum, printed beside the plot — and a curve that had fallen
	#         from a peak of 1.72 to 1.06 was read as "showing 1.7", in apparent contradiction to the
	#         economy chapter. The heading number must therefore be the SAME quantity that chapter
	#         prints, which is what this checks rather than the mere presence of a label.
	var g23 = _board()
	g23.server_mode = false
	g23.game_started = true
	g23.current_player = 0
	g23._stats_history.clear()
	g23._stats_combat.clear()
	g23._stats_combat_done.clear()
	g23.current_turn = 1
	g23._accumulate_combat_stats(0, [{"attacker_id": 0, "defender_id": 1,
		"attacker_fighter_losses": 10, "defender_fighter_losses": 17}], 1)   # peak: 1.70
	g23._record_stats_history()
	g23.current_turn = 2
	g23._accumulate_combat_stats(0, [{"attacker_id": 0, "defender_id": 1,
		"attacker_fighter_losses": 90, "defender_fighter_losses": 89}], 2)   # now: 106/100 = 1.06
	g23._record_stats_history()
	UiStrings.lang = "en"
	g23.ui_language = "en"
	var series23: Array = g23._stats_history[0]
	var ratio_fn := func(e: Dictionary) -> float: return g23._stats_entry_ratio(e)
	var title23: String = g23._stats_series_title(series23, "", ratio_fn, "Rate", false)
	if "1.06" not in title23:
		_fail("the chart heading does not show the CURRENT rate: %s (peak was 1.70)" % title23)
	if "1.7" in title23:
		_fail("the chart heading shows the peak instead of the current value: %s" % title23)
	# The same number the economy chapter prints, from the same totals — that is the whole claim.
	var eco23: String = g23._build_stats_text(g23._build_stats_snapshot(0), "economy")
	if "1.06" not in eco23:
		_fail("economy chapter and chart heading disagree: heading %s, chapter %s"
			% [title23, eco23.replace("\n", " | ")])
	# A trailing round with no rate at all must not blank the heading — the last DEFINED value wins.
	g23.current_turn = 3
	g23._record_stats_history()
	g23._stats_history[0][-1]["losses_f"] = 0
	g23._stats_history[0][-1]["kills_f"] = 0
	g23._stats_history[0][-1]["losses_b"] = 0
	g23._stats_history[0][-1]["kills_b"] = 0
	g23._stats_history[0][-1]["losses_c"] = 0
	g23._stats_history[0][-1]["kills_c"] = 0
	if "1.06" not in g23._stats_series_title(g23._stats_history[0], "", ratio_fn, "Rate", false):
		_fail("a trailing round without a rate blanked the heading: %s"
			% g23._stats_series_title(g23._stats_history[0], "", ratio_fn, "Rate", false))
	# Unbounded reads as such, and a plain series keeps its plain formatting.
	var inf_series: Array = [{"turn": 1, "kills_f": 5, "losses_f": 0}]
	if "∞" not in g23._stats_series_title(inf_series, "", ratio_fn, "Rate", false):
		_fail("an unbounded rate is not shown as ∞ in the heading")
	if g23._stats_series_title([{"turn": 1, "share": 0.42}], "share", Callable(), "Share", true) \
			!= "Share: 42%":
		_fail("percent heading formatted wrong: %s"
			% g23._stats_series_title([{"turn": 1, "share": 0.42}], "share", Callable(), "Share", true))
	g23.free()

	# ── 12b3. SC-25: picking a round in the chart. The hit test and the draw pass must agree on the
	#         geometry, and a pick must land on a RECORDED round — the series has gaps by design
	#         (SC-11), and reading out a round the player never saw would be an invention.
	var g24 = _board()
	g24.server_mode = false
	g24.game_started = true
	g24.current_player = 0
	g24._stats_history.clear()
	g24._stats_combat.clear()
	g24._stats_combat_done.clear()
	for t in [1, 2, 3, 8, 9]:                   # rounds 4-7 missed: a real gap
		g24.current_turn = t
		g24._record_stats_history()
	var ser24: Array = g24._stats_history[0]
	var chart := Control.new()
	chart.size = Vector2(700, 386)
	var lay24: Dictionary = g24._stats_chart_layout(chart, ser24)
	if int(lay24["t_first"]) != 1 or int(lay24["t_last"]) != 9:
		_fail("chart axis wrong: %s..%s" % [lay24["t_first"], lay24["t_last"]])
	var left: int = g24._stats_turn_at_x(ser24, float(lay24["pad_l"]), lay24)
	var right: int = g24._stats_turn_at_x(ser24, float(lay24["pad_l"]) + float(lay24["plot_w"]), lay24)
	if left != 1 or right != 9:
		_fail("the edges do not pick the first/last round: %d / %d" % [left, right])
	# Far outside the plot must clamp, not extrapolate into rounds that do not exist.
	if g24._stats_turn_at_x(ser24, -500.0, lay24) != 1 \
			or g24._stats_turn_at_x(ser24, 5000.0, lay24) != 9:
		_fail("a click outside the plot was not clamped to the recorded range")
	# A click inside the GAP snaps to a recorded round (3 or 8), never to 5, 6 or 7.
	var mid_x: float = float(lay24["pad_l"]) + float(lay24["plot_w"]) * (5.5 - 1.0) / 8.0
	var picked_gap: int = g24._stats_turn_at_x(ser24, mid_x, lay24)
	if picked_gap not in [3, 8]:
		_fail("a click inside a gap picked round %d, which was never recorded" % picked_gap)
	# SC-25a: a click SELECTS, always. The reported bug: a round covers ~60 px on a wide dialog, so a
	# click the player experienced as a new spot fell on the round already selected and — under the
	# old "same round again clears" rule — made the line vanish.
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.pressed = true
	ev.position = Vector2(float(lay24["pad_l"]), 40.0)
	g24._on_stats_chart_input(ev, chart)
	if g24._stats_selected_turn != 1:
		_fail("a click did not select the first round: %d" % g24._stats_selected_turn)
	var same_round_elsewhere := InputEventMouseButton.new()
	same_round_elsewhere.button_index = MOUSE_BUTTON_LEFT
	same_round_elsewhere.pressed = true
	# Well clear of the crosshair, but still nearest to the SAME round.
	same_round_elsewhere.position = Vector2(float(lay24["pad_l"]) + 3.0 * MainScript.STATS_PICK_CLEAR_PX, 40.0)
	if g24._stats_turn_at_x(ser24, same_round_elsewhere.position.x, lay24) != 1:
		_fail("the test's second click no longer lands on the same round — it proves nothing")
	g24._on_stats_chart_input(same_round_elsewhere, chart)
	if g24._stats_selected_turn != 1:
		_fail("a click %d px away on the SAME round cleared the line instead of keeping it (%d)"
			% [int(3.0 * MainScript.STATS_PICK_CLEAR_PX), g24._stats_selected_turn])
	# Aimed AT the line, it clears — that is the deliberate way back to "now".
	g24._on_stats_chart_input(ev, chart)
	if g24._stats_selected_turn != -1:
		_fail("a click on the crosshair itself did not clear the selection: %d" % g24._stats_selected_turn)
	# A release event must not select anything (or every click would fire twice).
	var up := InputEventMouseButton.new()
	up.button_index = MOUSE_BUTTON_LEFT
	up.pressed = false
	up.position = ev.position
	g24._on_stats_chart_input(ev, chart)
	g24._on_stats_chart_input(up, chart)
	if g24._stats_selected_turn != 1:
		_fail("the button RELEASE cleared the selection again: %d" % g24._stats_selected_turn)
	# The line is drawn where the hit test thinks it is — one derivation, used by both.
	if absf(g24._stats_x_for_turn(1, lay24) - float(lay24["pad_l"])) > 0.01:
		_fail("the crosshair x for the first round is %.1f, expected the plot's left edge %.1f"
			% [g24._stats_x_for_turn(1, lay24), float(lay24["pad_l"])])
	if absf(g24._stats_x_for_turn(9, lay24) - (float(lay24["pad_l"]) + float(lay24["plot_w"]))) > 0.01:
		_fail("the crosshair x for the last round misses the plot's right edge")
	# With a round picked, the heading reports THAT round and says which.
	UiStrings.lang = "en"
	g24.ui_language = "en"
	g24._stats_selected_turn = 2
	var head24: String = g24._stats_series_title(ser24, "production", Callable(), "Prod", false)
	if UiStrings.t("stats_chart_turn_tag") % 2 not in head24:
		_fail("the heading does not name the picked round: %s" % head24)
	var picked_txt: String = g24._stats_text_history()
	if ("%d" % 2) not in picked_txt or UiStrings.t("stats_history_pick_hint") in picked_txt:
		_fail("the chapter text does not spell out the picked round: %s" % picked_txt.replace("\n", " | "))
	g24._stats_selected_turn = -1
	if UiStrings.t("stats_history_pick_hint") not in g24._stats_text_history():
		_fail("without a selection the chapter does not mention that picking is possible")
	chart.free()
	g24.free()

	# ── 12c. SC-23: a revolt is fought partly against one's OWN ships. Driven through the real
	#        _process_rebellions(), because the two numbers the split needs (deserters, rebel
	#        strength) are computed there and only there — a hand-written report would prove that the
	#        accumulator can divide, not that the producer still supplies the divisor.
	var g14 = _real_board()
	g14.game_rebels_enabled = true
	g14.current_turn = 40
	# Dominance is measured against the AVERAGE of the active players, so a lone survivor scores
	# exactly 1.0 and can never revolt. p1 has to stay on the map — small, but alive.
	var weak := StarSystem.new()
	weak.system_id = 2
	weak.owner_id = 1
	weak.position = Vector2(3000, 0)
	weak.fighter_count = 1
	weak.production_rate = 1
	var three: Array[StarSystem] = [g14.systems[0], g14.systems[1], weak]
	g14.systems = three
	g14.systems[0].fighter_count = 60      # p0 heavy on both stars -> power ratio well past 1.3
	g14.systems[1].owner_id = 0            # a second p0 star: the "last system" rule blocks the revolt
	g14.systems[1].fighter_count = 60
	g14.systems[1].production_rate = 6
	g14.systems[1].battery_count = 0
	var rebelled := false
	for attempt in range(200):             # the revolt is a die roll; keep rolling until it lands
		g14.pending_combat_reports.clear()
		g14._stats_combat.clear()
		g14._stats_combat_foes.clear()
		g14._stats_combat_done.clear()
		g14.systems[1].owner_id = 0
		g14.systems[1].fighter_count = 60
		g14.systems[1].is_rebel = false
		g14.systems[1].rebellion_protected_until_turn = -1
		g14.current_turn += 1
		g14._process_rebellions()
		var reps: Array = g14.pending_combat_reports.get(0, [])
		if reps.is_empty():
			continue
		var rr: Dictionary = reps[-1]
		if not rr.get("is_rebellion", false):
			continue
		rebelled = true
		if not rr.has("rebellion_defectors"):
			_fail("the real rebellion report has no rebellion_defectors — the split has no divisor")
			break
		var defectors: int = int(rr["rebellion_defectors"])
		var rebels: int = int(rr["attacker_fighters"])
		if defectors <= 0:
			continue                       # need a revolt WITH deserters to test the split
		g14._accumulate_combat_stats(0, [rr], g14.current_turn)
		var tally: Dictionary = g14._stats_combat[0]
		# Every deserter is an own loss on top of the garrison's dead.
		var expect_lost: int = int(rr["defender_fighter_losses"]) + defectors
		if int(tally["losses_f"]) != expect_lost:
			_fail("deserters not counted as own losses: %d, expected %d (%d garrison + %d deserters)"
				% [int(tally["losses_f"]), expect_lost, int(rr["defender_fighter_losses"]), defectors])
		# Only the locally raised share of the fallen rebels is a kill.
		var expect_kills: int = roundi(float(rr["attacker_fighter_losses"])
			* (1.0 - float(defectors) / float(rebels)))
		if int(tally["kills_f"]) != expect_kills:
			_fail("own deserters were credited as kills: %d, expected %d of %d fallen rebels"
				% [int(tally["kills_f"]), expect_kills, int(rr["attacker_fighter_losses"])])
		if int(tally["kills_f"]) >= int(rr["attacker_fighter_losses"]) and defectors > 0:
			_fail("the whole rebel force counted as kills although %d of them were mine" % defectors)
		# The ships must not appear on both sides of the balance at once.
		if int(tally["kills_f"]) + defectors > int(rr["attacker_fighter_losses"]) + 1:
			_fail("the same ships are booked as kill AND as loss: %s" % tally)
		break
	if not rebelled:
		_fail("no rebellion fired in 200 attempts — the SC-23 split was never exercised")
	g14.free()

	# ── 12d. RB-21: mutual annihilation is a DRAW, not a rebel victory. `resolve_combat` reports a
	#        draw as winner -1 ("the system becomes neutral") and the rebels are ALSO attacker id -1,
	#        so the two cannot be told apart by winner id. A revolt nobody survived therefore handed
	#        the star the full rebel treatment — decaying rebel production plus the RB-14 reconquest
	#        penalty — and reported "the rebels take control with -", i.e. with nothing.
	#        Lives here because it is the same producer run as SC-23 above and feeds the same balance.
	#        Seeded: a draw needs both sides to hit zero in the SAME round, which is rare (none in 521
	#        revolts on an unequal board), so the case is pinned to the seed that produces it.
	var g15 = _draw_board()
	seed(28)                                    # verified: rebels 6 vs garrison 6, both wiped
	g15._process_rebellions()
	var dreps: Array = g15.pending_combat_reports.get(0, [])
	if dreps.is_empty() or not dreps[-1].get("is_rebellion", false):
		_fail("the seeded revolt did not fire — the RB-21 draw case was never exercised")
	else:
		var dr: Dictionary = dreps[-1]
		if int(dr["remaining_fighters"]) + int(dr["remaining_bombers"]) != 0:
			_fail("seed 28 no longer produces a mutual annihilation (%d survivors) — this test is "
				% int(dr["remaining_fighters"]) + "checking nothing; re-pin the seed")
		elif not dr.get("rebellion_draw", false):
			_fail("a revolt nobody survived is not marked as a draw: %s" % dr)
		if g15.systems[1].is_rebel:
			_fail("a drawn revolt still turned the star REBEL — decaying production and the RB-14 "
				+ "reconquest penalty for a rebellion that nobody won")
		# RB-22: the revolt was put down at the cost of the whole garrison — the star stays OWNED.
		if g15.systems[1].owner_id != 0 or g15.systems[1].fighter_count != 0:
			_fail("after a drawn revolt the star is owner %d with %d fighters, expected owner 0, empty"
				% [g15.systems[1].owner_id, g15.systems[1].fighter_count])
		# A put-down revolt earns the RB-20 protection window, and a draw IS a put-down revolt.
		if g15.systems[1].rebellion_protected_until_turn <= g15.current_turn:
			_fail("a drawn revolt did not earn the RB-20 protection window (until %d, turn %d)"
				% [g15.systems[1].rebellion_protected_until_turn, g15.current_turn])
		# The wording must not announce a takeover by a force that no longer exists, nor a plain win.
		for lang in ["de", "en"]:
			UiStrings.lang = lang
			g15.ui_language = lang
			var dtxt: String = g15._build_rebellion_outcome_text(dr)
			if UiStrings.t("cr_rebellion_draw") not in dtxt:
				_fail("%s: a drawn revolt is not reported as a draw: %s" % [lang, dtxt])
			if UiStrings.t("cr_rebels_seize").split("%")[0] in dtxt:
				_fail("%s: a drawn revolt still says the rebels seized control: %s" % [lang, dtxt])
	g15.free()

	# Positive control: a revolt the rebels actually WIN must still turn the star rebel, or the fix
	# above would have quietly disabled rebel stars altogether.
	var g16 = _draw_board()
	seed(60)                                    # verified: rebels win 6 vs 6 with survivors
	g16._process_rebellions()
	var wreps: Array = g16.pending_combat_reports.get(0, [])
	if wreps.is_empty() or not wreps[-1].get("is_rebellion", false):
		_fail("the seeded rebel victory did not fire — the positive control is missing")
	else:
		var wr: Dictionary = wreps[-1]
		if int(wr["remaining_fighters"]) <= 0 or str(wr["winner_name"]) != "Rebels":
			_fail("seed 60 no longer produces a rebel VICTORY — re-pin the seed")
		elif wr.get("rebellion_draw", false):
			_fail("a won revolt was marked as a draw: %s" % wr)
		elif not g16.systems[1].is_rebel:
			_fail("the rebels won but the star did not become rebel — rebel stars are gone")
	g16.free()

	# ── 12e. RB-21b: the same draw in a NORMAL battle. Here the star really does fall to nobody —
	#        that is `resolve_combat`'s draw rule and, unlike the rebellion case, deliberate — but the
	#        generic outcome line announced "Neutral wins with -", a victory for a party that never
	#        fought. Seeded for the same reason as 12d: a mutual wipe is rare.
	var g17 = _pvp_board(9)
	seed(503)                                   # verified: 9 attackers vs 6 defenders, both wiped
	g17._process_turn_end()
	var preps: Array = g17.pending_combat_reports.get(0, [])
	if preps.is_empty():
		_fail("the seeded attack produced no report — the RB-21b draw was never exercised")
	else:
		var pr: Dictionary = preps[-1]
		if int(pr["remaining_fighters"]) + int(pr["remaining_bombers"]) != 0:
			_fail("seed 503 no longer produces a mutual annihilation (%d left) — re-pin the seed"
				% int(pr["remaining_fighters"]))
		else:
			# RB-22: the defender keeps the emptied star — ownership does not hang on ships.
			if g17.systems[1].owner_id != 1 or g17.systems[1].fighter_count != 0:
				_fail("after a drawn battle the star is owner %d with %d fighters, expected the "
					% [g17.systems[1].owner_id, g17.systems[1].fighter_count]
					+ "DEFENDER (1) with an empty garrison")
			# Nobody conquered it, so no conquest penalty may be charged to the production rate.
			if g17.systems[1].production_rate != 4:
				_fail("a drawn battle charged a conquest penalty: production %d, expected 4"
					% g17.systems[1].production_rate)
			for lang in ["de", "en"]:
				UiStrings.lang = lang
				g17.ui_language = lang
				var ptxt: String = g17._build_battle_outcome_text(pr)
				if UiStrings.t("cr_battle_draw_holds").split("%")[0] not in ptxt:
					_fail("%s: a drawn battle is not reported as a draw: %s" % [lang, ptxt])
				if "Defender" not in ptxt:
					_fail("%s: the draw line does not say who keeps the star: %s" % [lang, ptxt])
	g17.free()

	# Positive control: an ordinary won battle must still name its winner and what is left standing.
	UiStrings.lang = "en"
	var g18 = _pvp_board(9)
	g18.ui_language = "en"
	var won := {"winner_id": 0, "winner_name": "Attacker",
		"remaining_fighters": 4, "remaining_bombers": 0}
	var wtxt: String = g18._build_battle_outcome_text(won)
	if "Attacker" not in wtxt or "4 F" not in wtxt:
		_fail("a won battle no longer names winner and survivors: %s" % wtxt)
	if UiStrings.t("cr_battle_draw_holds").split("%")[0] in wtxt:
		_fail("a won battle is reported as a draw: %s" % wtxt)
	# A defender that HOLDS with survivors is not a draw either, even when it is the neutral owner.
	var held: String = g18._build_battle_outcome_text({"winner_id": -1, "winner_name": "Neutral",
		"attacker_fighters": 5, "attacker_bombers": 0, "defender_fighters": 4, "defender_bombers": 0,
		"remaining_fighters": 3, "remaining_bombers": 0})
	if UiStrings.t("cr_battle_draw_neutral") in held:
		_fail("a neutral garrison that survived was reported as a draw: %s" % held)
	# An attacker wiped out by batteries over an EMPTY neutral star is not a mutual annihilation
	# either — the defender never had a ship to lose. This is what the "both brought ships" guard is
	# for; without it the line would claim a draw for a fight only one side was in.
	var batwipe: String = g18._build_battle_outcome_text({"winner_id": -1, "winner_name": "Neutral",
		"attacker_fighters": 5, "attacker_bombers": 0, "defender_fighters": 0, "defender_bombers": 0,
		"remaining_fighters": 0, "remaining_bombers": 0})
	if UiStrings.t("cr_battle_draw_neutral") in batwipe or UiStrings.t("cr_battle_draw_holds").split("%")[0] in batwipe:
		_fail("an attacker wiped over an empty star was reported as a mutual annihilation: %s" % batwipe)
	g18.free()

	# ── 12f. SC-24: the TERRITORIAL tally. Driven through the real turn resolution, because the
	#        field it rests on (`new_owner_id`) is only correct where ownership is already final —
	#        including the AL-57 reassignment to the top contributor, which `winner_id` does not see.
	var g19 = _pvp_board(40)                    # overwhelming: the attack goes through
	g19.systems[1].owner_id = -1                # ... against a NEUTRAL star
	g19._process_turn_end()
	var t19: Dictionary = g19._stats_territory.get(0, {})
	if int((t19.get("taken", {}) as Dictionary).get(-1, 0)) != 1:
		_fail("taking a neutral star was not counted as territory: %s" % t19)
	if not (t19.get("lost", {}) as Dictionary).is_empty():
		_fail("the attacker was charged with a loss: %s" % t19)
	# The DEFENDER's own books must show the mirror image — and nothing else.
	var g20 = _pvp_board(40)
	g20._process_turn_end()                     # star 1 belongs to p1 here
	var t20: Dictionary = g20._stats_territory.get(1, {})
	if int((t20.get("lost", {}) as Dictionary).get(0, 0)) != 1:
		_fail("the defender did not book the lost star against the attacker: %s" % t20)
	if not (t20.get("taken", {}) as Dictionary).is_empty():
		_fail("the defender was credited with taking something: %s" % t20)
	var t20a: Dictionary = g20._stats_territory.get(0, {})
	if int((t20a.get("taken", {}) as Dictionary).get(1, 0)) != 1:
		_fail("the attacker did not book the conquered star against its owner: %s" % t20a)
	# A battle that does NOT change hands must count nothing at all (positive control: it happened).
	var g21 = _pvp_board(2)                     # far too weak, the garrison holds
	g21._process_turn_end()
	if g21.pending_combat_reports.get(0, []).is_empty():
		_fail("the control attack produced no report — it never happened")
	var t21: Dictionary = g21._stats_territory.get(0, {"taken": {}, "lost": {}})
	if not ((t21.get("taken", {}) as Dictionary).is_empty() and (t21.get("lost", {}) as Dictionary).is_empty()):
		_fail("a repelled attack moved the territory tally: %s" % t21)
	# A revolt the rebels win is a star lost to REBELS, not to "Neutral" — they hold it.
	var g22 = _draw_board()
	seed(60)                                    # verified: the rebels win with survivors
	g22._process_rebellions()
	g22._accumulate_combat_stats(0, g22.pending_combat_reports.get(0, []), g22.current_turn)
	var t22: Dictionary = g22._stats_territory.get(0, {})
	if int((t22.get("lost", {}) as Dictionary).get(ShipTypes.STATS_FOE_REBELS, 0)) != 1:
		_fail("a star lost to a revolt is not booked against the rebels: %s" % t22)
	if (t22.get("lost", {}) as Dictionary).has(-1):
		_fail("the star lost to rebels was booked as lost to 'Neutral': %s" % t22)
	# Rendering, both languages, and the block must stay silent when nothing changed hands.
	for lang in ["de", "en"]:
		UiStrings.lang = lang
		g20.ui_language = lang
		var ttxt: String = g20._build_stats_text(g20._build_stats_snapshot(0), "economy")
		if UiStrings.t("stats_territory_head") not in ttxt:
			_fail("%s: the territory block is missing although a star was taken: %s"
				% [lang, ttxt.replace("\n", " | ")])
		g21.ui_language = lang
		var qtxt: String = g21._build_stats_text(g21._build_stats_snapshot(0), "economy")
		if UiStrings.t("stats_territory_head") in qtxt:
			_fail("%s: the territory block appears although nothing changed hands" % lang)
	# Save round-trip, int keys on the outer and inner level (the middle one is "taken"/"lost").
	var t_wire = JSON.parse_string(JSON.stringify(
		GameStateSerializer._serialize_stats_territory(g20._stats_territory)))
	var t_back: Dictionary = GameStateSerializer._deserialize_stats_territory(t_wire)
	if not t_back.has(0) or int(((t_back[0] as Dictionary)["taken"] as Dictionary).get(1, 0)) != 1:
		_fail("the territory tally did not survive the save round-trip: %s" % t_back)
	g19.free()
	g20.free()
	g21.free()
	g22.free()

	# ── 13b. SC-21: the same tally, split by opponent. Rebels and marauders are NOT player ids —
	#        a revolt has no owner at all and a marauder raid arrives as owner -2 — so a split that
	#        only knows player ids would silently drop exactly the fights the totals do count.
	var g8 = _board()
	g8.server_mode = false
	g8.player_count = 3
	var p2 := Player.new(2, "P2")
	g8.players.append(p2)
	g8.current_turn = 30
	# A rebellion in my own garrison (the report the real producer builds carries defender_id).
	# SC-23: no deserters here, so the whole rebel force was locally raised and every fallen rebel
	# is a real kill — the boundary case of the split checked in ── 12c.
	g8._accumulate_combat_stats(0, [{"is_rebellion": true, "defender_id": 0,
		"rebellion_defectors": 0, "attacker_fighters": 11,
		"defender_fighter_losses": 6, "defender_bomber_losses": 0,
		"attacker_fighter_losses": 11, "attacker_bomber_losses": 0}], 30)
	# A marauder raid on me (owner id -2), a neutral star I took, a rebel star I put down, and two
	# different human opponents — each must land in its own bucket.
	g8.current_turn = 31
	g8._accumulate_combat_stats(0, [
		{"attacker_id": ShipTypes.MARAUDER_OWNER_ID, "defender_id": 0,
			"attacker_fighter_losses": 4, "defender_fighter_losses": 7},
		{"attacker_id": 0, "defender_id": -1,
			"attacker_fighter_losses": 1, "defender_fighter_losses": 9},
		{"attacker_id": 0, "defender_id": -1, "defender_is_rebel": true,
			"attacker_fighter_losses": 2, "defender_fighter_losses": 5},
		{"attacker_id": 0, "defender_id": 1,
			"attacker_fighter_losses": 3, "defender_fighter_losses": 8},
		{"attacker_id": 2, "defender_id": 0,
			"attacker_fighter_losses": 10, "defender_fighter_losses": 12},
	], 31)
	var foes: Dictionary = g8._stats_combat_foes[0]
	var expect := {
		ShipTypes.STATS_FOE_REBELS: {"losses_f": 6 + 2, "kills_f": 11 + 5},
		ShipTypes.MARAUDER_OWNER_ID: {"losses_f": 7, "kills_f": 4},
		-1: {"losses_f": 1, "kills_f": 9},
		1: {"losses_f": 3, "kills_f": 8},
		2: {"losses_f": 12, "kills_f": 10},
	}
	for key in expect:
		if not foes.has(key):
			_fail("opponent bucket %d missing entirely: %s" % [key, foes.keys()])
			continue
		for field in expect[key]:
			if int(foes[key][field]) != int(expect[key][field]):
				_fail("bucket %d %s = %d, expected %d" % [key, field, int(foes[key][field]),
					int(expect[key][field])])
	# A rebel star must NOT be booked as "Neutral" just because a rebel garrison has no owner id.
	if foes.has(-1) and int(foes[-1]["kills_f"]) != 9:
		_fail("the rebel star was counted as a neutral conquest: %s" % foes[-1])
	# The split must add up to the total it is printed under — that is the whole claim it makes.
	var sum_l := 0
	var sum_k := 0
	for key in foes:
		sum_l += int(foes[key]["losses_f"])
		sum_k += int(foes[key]["kills_f"])
	if sum_l != int(g8._stats_combat[0]["losses_f"]) or sum_k != int(g8._stats_combat[0]["kills_f"]):
		_fail("per-opponent rows do not add up to the total: %d/%d vs %s" % [
			sum_l, sum_k, g8._stats_combat[0]])
	# A lossless report must not open an empty opponent row (it would read as "we fought").
	g8.current_turn = 32
	var rows_before: int = foes.size()
	g8._accumulate_combat_stats(0, [{"is_shield_crossing": true, "shield_owner_id": 0,
		"crosser_id": 1, "killed_fighters": 0, "killed_bombers": 0}], 32)
	if g8._stats_combat_foes[0].size() != rows_before:
		_fail("a crossing that cost nothing opened an opponent row")
	# Rendering: every bucket names itself, in both languages, and the factions are not printed as
	# raw ids or as "Neutral".
	for lang in ["de", "en"]:
		UiStrings.lang = lang
		g8.ui_language = lang
		var foe_txt: String = g8._build_stats_text(g8._build_stats_snapshot(0), "economy")
		for needed in [UiStrings.t("stats_foe_rebels"), UiStrings.t("marauders"), "P2"]:
			if not (needed in foe_txt):
				_fail("%s: opponent '%s' missing from the balance: %s" % [
					lang, needed, foe_txt.replace("\n", " | ")])
		if "-3" in foe_txt or "-2 " in foe_txt:
			_fail("%s: a bucket id leaked into the text: %s" % [lang, foe_txt.replace("\n", " | ")])
	# And it survives the save round-trip with int keys on BOTH levels — a float key silently
	# misses every lookup even though `==` says the numbers are equal.
	var foe_wire = JSON.parse_string(JSON.stringify(
		GameStateSerializer._serialize_stats_foes(g8._stats_combat_foes)))
	var foe_back: Dictionary = GameStateSerializer._deserialize_stats_foes(foe_wire)
	if not foe_back.has(0) or not (foe_back[0] as Dictionary).has(ShipTypes.STATS_FOE_REBELS):
		_fail("the per-opponent split did not survive the save round-trip: %s" % foe_back)
	elif typeof((foe_back[0] as Dictionary).keys()[0]) != TYPE_INT:
		_fail("opponent keys came back as %s, not int" % \
			type_string(typeof((foe_back[0] as Dictionary).keys()[0])))
	g8.free()

	# ── 13c. The two fields the split leans on must come out of the REAL combat loop, not out of a
	#        dict I typed myself: `defender_is_rebel` (a rebel garrison is neutral by owner id) and
	#        the attacker id of a marauder raid. Driven through _process_turn_end().
	var g9 = _real_board()
	g9.systems[1].is_rebel = true          # star 1 is in revolt, not simply unowned
	var reb_fleet := Fleet.new(0, 25, 0, 1, 5, 100.0)
	reb_fleet.source_system_id = 0
	reb_fleet.target_system_id = 1
	var rf_list: Array[Fleet] = [reb_fleet]
	g9.fleets_in_transit = rf_list
	g9._process_turn_end()
	var real_reports: Array = g9.pending_combat_reports.get(0, [])
	if real_reports.is_empty():
		_fail("retaking a rebel star produced no report at all")
	elif not real_reports[-1].has("defender_is_rebel"):
		_fail("the real combat report carries no defender_is_rebel — the split cannot tell a revolt "
			+ "from an unowned star")
	var real_foes: Dictionary = g9._stats_combat_foes.get(0, {})
	if not real_foes.has(ShipTypes.STATS_FOE_REBELS):
		_fail("putting down a revolt was booked as %s, not as rebels" % real_foes.keys())
	elif real_foes.has(-1):
		_fail("the same battle ALSO opened a neutral row: %s" % real_foes)
	g9.free()

	# Same for a marauder raid: it arrives as owner id -2 and must land in its own bucket.
	var g10 = _real_board()
	g10.systems[1].owner_id = 0            # my star …
	g10.systems[1].fighter_count = 10
	var raid := Fleet.new(ShipTypes.MARAUDER_OWNER_ID, 25, 1, 1, 5, 100.0)
	raid.source_system_id = -1
	raid.target_system_id = 1
	raid.spawn_position = Vector2(0, 0)
	var raid_list: Array[Fleet] = [raid]
	g10.fleets_in_transit = raid_list
	g10._process_turn_end()
	var raid_foes: Dictionary = g10._stats_combat_foes.get(0, {})
	if not raid_foes.has(ShipTypes.MARAUDER_OWNER_ID):
		_fail("a marauder raid was not booked against the marauders: %s" % raid_foes.keys())
	g10.free()

	# ── 14. Save → load. Both series travel in the save (serialize writes them), but the SP load path
	#       clears every per-game collection and restores through _apply_network_state(), which was
	#       written for the multiplayer state and never carries them. The numbers were written and
	#       then dropped on load: "no battles yet" on a game with 70 kills in its own save file.
	#       Driven through the REAL serializer + a JSON hop, since that is what a save file is.
	var g6 = _board()
	g6.server_mode = false
	g6.game_started = true
	g6.current_player = 0
	g6.current_turn = 21
	g6._record_stats_history()
	g6._accumulate_combat_stats(0, [{"attacker_id": 0, "defender_id": -1,
		"attacker_fighter_losses": 4, "defender_fighter_losses": 9}], 21)
	var saved_tally: Dictionary = (g6._stats_combat[0] as Dictionary).duplicate()
	var saved_points: int = (g6._stats_history[0] as Array).size()
	if int(saved_tally["kills_f"]) != 9:
		_fail("taking a NEUTRAL star was not counted at all: %s" % saved_tally)
	var save_state = JSON.parse_string(JSON.stringify(GameStateSerializer.serialize(g6)))
	if save_state == null:
		_fail("the serialized game state is not JSON-round-trippable")
	else:
		var g7 = _board()
		g7.current_turn = 21
		g7._restore_stats_from_state(save_state)
		if not g7._stats_combat.has(0):
			_fail("the loaded game lost the combat tally although the save carries it")
		elif g7._stats_combat[0] != saved_tally:
			_fail("tally changed across save/load: %s vs %s" % [g7._stats_combat[0], saved_tally])
		elif typeof(g7._stats_combat[0]["kills_f"]) != TYPE_INT:
			_fail("counters came back as floats — JSON hazard, arithmetic on them would drift")
		if (g7._stats_history.get(0, []) as Array).size() != saved_points:
			_fail("the history curve did not survive the load: %d of %d points" % [
				(g7._stats_history.get(0, []) as Array).size(), saved_points])
		# And the restored numbers must actually reach the screen.
		UiStrings.lang = "en"
		g7.ui_language = "en"
		var eco_txt: String = g7._build_stats_text(g7._build_stats_snapshot(0), "economy")
		if UiStrings.t("stats_combat_none") in eco_txt:
			_fail("a loaded game still reports 'no battles yet': %s" % eco_txt.replace("\n", " | "))
		g7.free()
	g6.free()

	# A save from BEFORE the per-opponent split (totals, no breakdown) must not print rows that
	# fail to add up to the totals above them — the old total belongs in the unattributed bucket.
	var g11 = _board()
	g11.current_turn = 21
	g11._restore_stats_from_state({"stats_combat": {"0": {"losses_f": 44, "kills_f": 70}}})
	var legacy: Dictionary = g11._stats_combat_foes.get(0, {})
	if legacy.size() != 1 or not legacy.has(ShipTypes.STATS_FOE_UNKNOWN):
		_fail("a pre-SC-21 save produced %s instead of one unattributed row" % legacy)
	elif int(legacy[ShipTypes.STATS_FOE_UNKNOWN]["kills_f"]) != 70:
		_fail("the old total was not carried over intact: %s" % legacy)
	# But a save that HAS the breakdown must keep it, not be overwritten by the fallback.
	g11._restore_stats_from_state({
		"stats_combat": {"0": {"losses_f": 44, "kills_f": 70}},
		"stats_combat_foes": {"0": {"1": {"losses_f": 44, "kills_f": 70}}}})
	if not (g11._stats_combat_foes[0] as Dictionary).has(1):
		_fail("the fallback overwrote a breakdown the save actually carried: %s" % g11._stats_combat_foes[0])
	g11.free()

	g.free()
	g2.free()
	_check_diplomacy_chapter()   # SC-28
	_check_bloc_numbers()        # SC-28b
	var ok := _fails.is_empty()
	print("[stats] RESULT %s — memory-only, unknown stays unknown, gaps kept, losses attributed%s" % [
		"PASS" if ok else "FAIL", "" if ok else " (%d check(s) failed)" % _fails.size()])
	quit(0 if ok else 1)


## RB-21b board: one attack, `att` fighters against a 6-fighter enemy star. 9 vs 6 puts the two
## sides close enough (the defender bonus is on) that a mutual wipe is reachable at all.
func _pvp_board(att: int):
	var g = MainScript.new()
	g.server_mode = false
	g.game_started = true
	g.current_turn = 5
	g.player_count = 2
	g.current_player = 0
	g.game_rebels_enabled = false
	g.game_marauders_enabled = false
	g.game_contested_enabled = false
	g.alliances = []
	g.stations = []
	g.shield_lines = []
	g.system_memory = {0: {}, 1: {}}

	var s0 := StarSystem.new()
	s0.system_id = 0
	s0.owner_id = 0
	s0.position = Vector2(0, 0)
	s0.fighter_count = 30
	s0.production_rate = 3
	var s1 := StarSystem.new()
	s1.system_id = 1
	s1.owner_id = 1
	s1.position = Vector2(100, 0)
	s1.fighter_count = 6
	s1.production_rate = 4
	var sl: Array[StarSystem] = [s0, s1]
	g.systems = sl

	var pl: Array[Player] = [Player.new(0, "Attacker"), Player.new(1, "Defender")]
	g.players = pl
	var f := Fleet.new(0, att, 0, 1, 5, 100.0)
	f.source_system_id = 0
	f.target_system_id = 1
	var fl: Array[Fleet] = [f]
	g.fleets_in_transit = fl
	return g


## RB-21 board: p0 dominant (a big fortified home star that cannot revolt) plus one SMALL star whose
## garrison and rebel force come out even — a draw needs both sides to reach zero in the same round,
## which effectively never happens on lopsided numbers. p1 stays alive because dominance is measured
## against the average of the ACTIVE players: a lone survivor scores exactly 1.0 and never revolts.
func _draw_board():
	var g = MainScript.new()
	g.server_mode = false
	g.game_started = true
	g.current_turn = 40
	g.player_count = 2
	g.current_player = 0
	g.game_marauders_enabled = false
	g.game_contested_enabled = false
	g.alliances = []
	g.stations = []
	g.shield_lines = []
	g.system_memory = {0: {}, 1: {}}

	var s0 := StarSystem.new()
	s0.system_id = 0
	s0.owner_id = 0
	s0.position = Vector2(0, 0)
	s0.fighter_count = 30
	s0.production_rate = 3
	s0.battery_count = ShipTypes.MAX_BATTERIES   # immune, so only the small star can rise
	var s1 := StarSystem.new()
	s1.system_id = 1
	s1.owner_id = 0
	s1.position = Vector2(200, 0)
	s1.fighter_count = 6
	s1.production_rate = 2
	var s2 := StarSystem.new()
	s2.system_id = 2
	s2.owner_id = 1
	s2.position = Vector2(3000, 0)
	s2.fighter_count = 1
	s2.production_rate = 1
	var sl: Array[StarSystem] = [s0, s1, s2]
	g.systems = sl

	var pl: Array[Player] = [Player.new(0, "P0"), Player.new(1, "P1")]
	g.players = pl
	var fl: Array[Fleet] = []
	g.fleets_in_transit = fl
	return g


## A board the real turn resolution can run on: two stars close enough for a one-turn flight, the
## optional modules off so nothing but the arriving fleet moves, and server_mode false so the
## client-side accumulation actually runs.
func _real_board():
	var g = MainScript.new()
	g.server_mode = false
	g.game_started = true
	g.current_turn = 5
	g.player_count = 2
	g.current_player = 0
	g.game_rebels_enabled = false      # no NEW revolts — this board tests the ones it stages itself
	g.game_marauders_enabled = false   # no spawner; the raid fleet is placed by hand
	g.game_contested_enabled = false
	g.game_victory_condition = "dom60"
	g.alliances = []
	g.stations = []
	g.shield_lines = []
	g.system_memory = {0: {}, 1: {}}

	var s0 := StarSystem.new()
	s0.system_id = 0
	s0.owner_id = 0
	s0.position = Vector2(0, 0)
	s0.fighter_count = 30
	s0.production_rate = 3
	var s1 := StarSystem.new()
	s1.system_id = 1
	s1.owner_id = -1
	s1.position = Vector2(100, 0)
	s1.fighter_count = 8
	s1.production_rate = 4
	var sys_list: Array[StarSystem] = [s0, s1]
	g.systems = sys_list

	var p0 := Player.new(0, "P0")
	var p1 := Player.new(1, "P1")
	var plist: Array[Player] = [p0, p1]
	g.players = plist
	return g


## Two stars, one each; p0 also has a fleet in transit. p1 knows nothing about p0 to begin with.
## SC-28: the alliance chapter reads two GLOBAL lists (`alliances`, `alliance_negotiations`) and the
## relationship ledger — all three hold every pair in the game. AL-71 says a viewer sees only rows they
## are part of, so this is exactly the place where a leak would appear. Positive control included: the
## foreign pact must be INVISIBLE while playing and VISIBLE at full_reveal, otherwise the check would
## also pass on a snapshot that simply returns nothing.
func _check_diplomacy_chapter() -> void:
	var g = _board()
	g.player_count = 4
	while g.players.size() < 4:
		g.players.append(Player.new(g.players.size(), "p%d" % g.players.size()))
	# p0 (the viewer) had a pact with p1 that p1 broke; p2 and p3 are allied behind the fog.
	g.alliances = [
		{"id": "al_0", "player_a": 0, "player_b": 1, "formed_turn": 3, "notice_rounds": 2,
			"status": "dissolved", "terminated_by": 1, "termination_turn": 9},
		{"id": "al_1", "player_a": 2, "player_b": 3, "formed_turn": 4, "notice_rounds": 2,
			"status": "active", "terminated_by": -1, "termination_turn": -1},
	]
	g.alliance_negotiations = []
	g._relations = {
		1: {0: {"attacks": 4, "systems_taken": 2, "betrayals": [9], "gifts": 0, "last_turn": 9}},
		2: {3: {"attacks": 7, "systems_taken": 3, "betrayals": [], "gifts": 0, "last_turn": 8}},
	}

	var d: Dictionary = g._build_stats_diplomacy(0, false)
	var ids: Array = []
	for pact in d["pacts"]:
		ids.append("%d-%d" % [int(pact["a"]), int(pact["b"])])
	if not "0-1" in ids:
		_fail("SC-28: the viewer's own pact is missing")
	if "2-3" in ids:
		_fail("SC-28: FoW LEAK — the foreign pact p2/p3 is visible while playing")
	if d["ledger"].has(2) or d["ledger"].has(3):
		_fail("SC-28: FoW LEAK — the ledger shows a row between two third parties")
	if not d["ledger"].has(1):
		_fail("SC-28: the viewer's own ledger row against p1 is missing")

	# Positive control: at game end everything opens up, like the opponents chapter.
	var full: Dictionary = g._build_stats_diplomacy(0, true)
	var fids: Array = []
	for pact2 in full["pacts"]:
		fids.append("%d-%d" % [int(pact2["a"]), int(pact2["b"])])
	if not "2-3" in fids:
		_fail("SC-28: full_reveal still hides the foreign pact — the leak check proves nothing")

	# The line the chapter exists for: who ended the pact, and when.
	var snap := {"player_id": 0, "full_reveal": false, "diplomacy": d}
	var text: String = g._stats_text_diplomacy(snap)
	if not ("9" in text and "broke the pact" in text or "gebrochen" in text):
		_fail("SC-28: the rendered text does not report the betrayal — got: %s" % text.substr(0, 200))
	g.free()


## SC-28b: the bloc aggregates. Shares, not a "bloc dominance" ratio — and the caveat that revolts still
## count individual dominance has to be on screen, or the share implies a risk that does not exist.
func _check_bloc_numbers() -> void:
	var g = _board()
	g.player_count = 4
	while g.players.size() < 4:
		g.players.append(Player.new(g.players.size(), "p%d" % g.players.size()))
	g.alliances = [{"id": "al_0", "player_a": 0, "player_b": 1, "formed_turn": 3, "notice_rounds": 2,
		"status": "active", "terminated_by": -1, "termination_turn": -1}]
	g.alliance_negotiations = []
	g._relations = {}
	var d: Dictionary = g._build_stats_diplomacy(0, false)
	var bloc: Dictionary = d.get("bloc", {})
	if bloc.is_empty():
		_fail("SC-28b: no bloc block despite an ACTIVE pact")
		g.free()
		return
	if int(bloc["systems"]) != 2:
		_fail("SC-28b: combined star count wrong — expected 2, got %d" % int(bloc["systems"]))
	var share: float = float(bloc["power_share"])
	if share <= 0.0 or share > 1.0:
		_fail("SC-28b: power share out of range: %f" % share)
	# Both members are the only two players holding anything on this board, so the bloc holds everything.
	if share < 0.99:
		_fail("SC-28b: the bloc holds every star but its share reads %.2f" % share)
	var mine: float = float(bloc["my_share_of_bloc"])
	if mine <= 0.0 or mine >= 1.0:
		_fail("SC-28b: own share of the bloc implausible: %f" % mine)
	var snap := {"player_id": 0, "full_reveal": false, "diplomacy": d, "players_left": 4}
	var text: String = g._stats_text_diplomacy(snap)
	# Assert the WIRING, not the wording: the renderer must emit the note that the bloc is not summed.
	# Matching on a phrase breaks the moment the text is rephrased or the language changes — which is
	# exactly what happened once here.
	var note: String = g._t("stats_diplo_bloc_revolt_note")
	if note.strip_edges().is_empty():
		_fail("SC-28b: the revolt note has no translation")
	elif not note in text:
		_fail("SC-28b: the revolt note is missing — the share would imply a risk that does not exist")
	print("[stats]   bloc sample:\n%s" % text)
	g.free()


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
