extends SceneTree

## MP integration test (ToDo #2 / #3) — drives a real headless server over the wire.
##
## Scenarios (pass with `-- --scenario=<name>`):
##   modules_on   — stations+patrols ENABLED: a build_station and a patrol order must take effect
##                  (positive control; without it "nothing happened" would prove nothing)
##   modules_off  — stations+patrols DISABLED: the SAME orders must be dropped, and the state's
##                  ruleset must report them off (RS-15/RS-16)
##   standing     — a standing order must run AFTER the manual orders (TR-06): the manual fleet keeps
##                  its full requested size instead of finding the source already swept empty
##   protocol     — the version handshake (NET-13/NET-14): a mismatched protocol is rejected before
##                  routing, the matching one is accepted. This is the guard for the rule that
##                  PROTOCOL_VERSION must be bumped on every change to the message catalogue.

var _ws: WebSocketPeer
var _scenario := "modules_on"
var _phase := "connect"
var _state: Dictionary = {}
var _my_id := -1
var _home_id := -1
var _sent_orders := false
var _t0: int = Time.get_ticks_msec()
var _game_code := ""
var _turns_played := 0
var _alliance_turn := -1
var _approved := false
var _eliminated := false
var _game_over := false
const DIPLO_SEED := 424242    # pinned so the offer outcome is reproducible
const MODULES_SEED := 909090  # pinned so the station position is always accepted (see _settings)
const DIPLO_TURNS := 12       # hard cap; the offer is answered within a couple of rounds
const FORTRESS_SLOT := 3      # the AI the human offers to
var _log: Array[String] = []
const MANUAL_FIGHTERS := 12

func _init() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--scenario="):
			_scenario = a.substr("--scenario=".length())
	print("[mp] scenario: ", _scenario)
	_ws = WebSocketPeer.new()
	if _ws.connect_to_url("ws://127.0.0.1:7778") != OK:
		print("[mp] connect failed"); quit(1)

func _process(_d: float) -> bool:
	_ws.poll()
	if _ws.get_ready_state() == WebSocketPeer.STATE_OPEN and _phase == "connect":
		if _scenario == "protocol":
			_phase = "protocol_bad"
			_send({"type": "list_games", "protocol": ShipTypes.PROTOCOL_VERSION + 998})
			print("[mp] list_games sent with a WRONG protocol version")
			return false
		_phase = "creating"
		var modules_on: bool = _scenario != "modules_off"
		_send({
			"type": "create_game", "protocol": ShipTypes.PROTOCOL_VERSION,
			"player_name": "IntegrationTest",
			"settings": _settings(modules_on),
		})
		print("[mp] create_game sent (stations/patrols = %s)" % modules_on)
	while _ws.get_available_packet_count() > 0:
		var msg = JSON.parse_string(_ws.get_packet().get_string_from_utf8())
		if typeof(msg) == TYPE_DICTIONARY:
			_handle(msg)
	# The diplomacy scenario plays DIPLO_TURNS four-player rounds, so it needs a longer leash.
	var deadline_ms: int = 240000 if _scenario == "diplomacy" else 90000
	if Time.get_ticks_msec() - _t0 > deadline_ms:
		print("[mp] TIMEOUT in phase ", _phase)
		_report(false, "timed out")
		return true
	return _phase == "done"

## Per-scenario lobby settings. diplomacy needs several AI players and the diplomacy module; the rest
## run the minimal 1-human + 1-AI game.
func _settings(modules_on: bool) -> Dictionary:
	if _scenario == "diplomacy":
		return {
			"max_players": 4,
			"slots": [{"type": "human"},
				{"type": "ai", "tactic": Player.AiTactic.BALANCED},
				{"type": "ai", "tactic": Player.AiTactic.ECONOMY},
				{"type": "ai", "tactic": Player.AiTactic.FORTRESS}],
			"galaxy_size": "small", "victory": "dom60", "public": false,
			"diplomacy": true, "seed": DIPLO_SEED,
		}
	return {
		"max_players": 2,
		"slots": [{"type": "human"}, {"type": "ai", "tactic": Player.AiTactic.BALANCED}],
		"galaxy_size": "small", "victory": "dom60", "public": false,
		"stations": modules_on, "patrols": modules_on,
		# Pinned like DIPLO_SEED: without it every run drew a fresh map, and modules_on failed
		# intermittently. _free_station_position() can only avoid the systems this FoW-limited client
		# can SEE, so on some maps it proposes a spot the server then rejects — a flaky red that
		# teaches you to ignore the suite.
		"seed": MODULES_SEED,
		# keep the rest at their defaults so only the tested modules differ
	}


func _send(d: Dictionary) -> void:
	_ws.send_text(JSON.stringify(d))

func _handle(msg: Dictionary) -> void:
	match str(msg.get("type", "")):
		"game_joined":
			_my_id = int(msg.get("player_id", -1))
			_game_code = str(msg.get("game_code", ""))
			_send({"type": "start_game"})
		"error":
			var text := str(msg.get("message", ""))
			print("[mp] server error: ", text)
			if _scenario == "protocol" and _phase == "protocol_bad":
				if not text.contains("protocol version mismatch"):
					_report(false, "wrong protocol was rejected, but not with a version-mismatch error")
					return
				_log.append("mismatch rejected: " + text)
				_phase = "protocol_good"
				_send({"type": "list_games", "protocol": ShipTypes.PROTOCOL_VERSION})
				print("[mp] list_games sent with the MATCHING protocol version")
		"game_list":
			if _scenario == "protocol":
				if _phase == "protocol_good":
					_report(true, "mismatch rejected, matching version accepted")
				else:
					_report(false, "the WRONG protocol version was accepted — the handshake is not enforced")
		"game_started":
			_state = msg.get("state", {})
			_on_started()
		"turn_resolved":
			_state = msg.get("state", {})
			if bool(msg.get("eliminated", false)):
				_eliminated = true
			_on_resolved()
		"game_over":
			_game_over = true
			if _scenario == "diplomacy":
				_evaluate_diplomacy()

func _on_started() -> void:
	_phase = "playing"
	for s in _state.get("systems", []):
		if int(s.get("owner_id", -2)) == _my_id:
			_home_id = int(s.get("system_id", -1))
			break
	if _home_id < 0:
		_report(false, "no owned system in the initial state")
		return
	print("[mp] game started, my home system = S%d" % _home_id)
	if _scenario == "diplomacy":
		# Offer the FORTRESS AI a bare alliance (no ship terms → no logistics to settle). Its reply is
		# produced by _evaluate_incoming_offer on the SERVER — the very heuristic path the sim harness
		# never runs. A fresh, payment-free offer from a non-hostile neighbour is accepted.
		# FUT-49 Stufe 5 (AL-104) — die Sichtstufen MUESSEN ueber die Leitung ueberleben. Bewusst 1 und
		# TELEMETRY_MAX: keiner der beiden ist die Vorgabe, sonst bestuende der Riegel auch dann, wenn der
		# Server die Stufen verwirft und auffuellt. Genau das tat er vor diesem Commit.
		_send({"type": "alliance_negotiate", "target_id": FORTRESS_SLOT,
			"terms": {"notice_rounds": 1, "telemetry_a": 1, "telemetry_b": ShipTypes.TELEMETRY_MAX}})
		print("[mp] human offered FORTRESS (p%d) a bare alliance" % FORTRESS_SLOT)
		_sent_orders = true
		_send({"type": "end_turn"})
		return
	if _scenario == "standing":
		_orders_standing()
	else:
		_orders_modules()
	_sent_orders = true
	_send({"type": "end_turn"})

## Scenario modules_on / modules_off — one station build and one patrol from the home system.
func _orders_modules() -> void:
	var pos: Vector2 = _free_station_position()
	if pos == Vector2.INF:
		_report(false, "found no valid station position")
		return
	_send({"type": "build_station", "protocol": ShipTypes.PROTOCOL_VERSION, "x": pos.x, "y": pos.y})
	var home_pos: Vector2 = _system_pos(_home_id)
	_send({"type": "patrol", "source": _home_id, "x": home_pos.x + 60.0, "y": home_pos.y,
		"fighters": 3, "bombers": 0, "cyclic": false})
	print("[mp] sent build_station @(%d,%d) and a patrol from S%d" % [pos.x, pos.y, _home_id])

## Scenario standing — a standing order that would empty the home system, plus a manual fleet.
## If standing ran FIRST (pre-FUT-46), the manual fleet would find the source already swept.
func _orders_standing() -> void:
	# One visible target is enough: what distinguishes the two orderings is the SIZE of the manual fleet.
	# Manual first → a fleet of exactly MANUAL_FIGHTERS exists; standing first → the source is already
	# swept down to the garrison and the manual send is clamped to a few ships.
	var targets: Array = _two_other_systems()
	if targets.is_empty():
		_report(false, "no visible non-owned system to send to")
		return
	var tgt: int = targets[0]
	_send({"type": "set_standing_orders", "orders": [{
		"source_id": _home_id, "target_id": tgt,
		"fighter_garrison": 2, "bomber_garrison": 0, "split_send": true}]})
	_send({"type": "send_fleet", "source": _home_id, "target": tgt,
		"fighters": MANUAL_FIGHTERS, "bombers": 0})
	print("[mp] standing order S%d→S%d (garrison 2) + manual %d fighters to the same target" % [
		_home_id, tgt, MANUAL_FIGHTERS])

func _on_resolved() -> void:
	if not _sent_orders:
		return
	if _scenario == "diplomacy":
		_turns_played += 1
		# Approve our OWN offer once it appears in our state — an alliance needs BOTH parties in
		# approved_by, and the proposer is not auto-approved. With empty terms there is no logistics to
		# settle first. FORTRESS approves on its side via _evaluate_incoming_offer (the tested path); the
		# alliance forms once both are in.
		# ⚠ Approve ONLY our own offer to FORTRESS. Approving every negotiation in sight — which an earlier
		# version of this test did — makes the human accept UNRELATED proposals: once the heuristic began
		# choosing partners properly, p1 offered too, the human took it, and was then bound, which blocks
		# the very pact the scenario is about.
		if not _approved:
			for neg in _state.get("negotiations", []):
				if int(neg.get("partner_id", -1)) == FORTRESS_SLOT:
					var trm: Dictionary = neg.get("terms", {})
					_tel_seen = true
					_tel_ok = int(trm.get("telemetry_a", -1)) == 1 \
						and int(trm.get("telemetry_b", -1)) == ShipTypes.TELEMETRY_MAX
					if not _tel_ok:
						_log.append("telemetry levels did NOT survive the wire: %s" % str(trm))
					_send({"type": "alliance_approve", "negotiation_id": str(neg.get("negotiation_id", ""))})
					_approved = true
					print("[mp] human approved its own offer to FORTRESS")
					break
		# The claim is settled the instant the alliance is active: FORTRESS ran _evaluate_incoming_offer
		# on the server and accepted. Stop there rather than play a degenerating game further.
		if _human_fortress_alliance_active():
			_alliance_turn = _turns_played
			_evaluate_diplomacy()
		elif _turns_played < DIPLO_TURNS:
			_send({"type": "end_turn"})
		else:
			_evaluate_diplomacy()
		return
	if _scenario == "standing":
		var manual_ok := false
		var standing_ok := false
		for f in _state.get("fleets", []):
			if int(f.get("owner_id", -1)) != _my_id or f.get("is_patrol", false):
				continue
			var n := int(f.get("fighter_count", 0))
			_log.append("fleet →S%d f%d" % [int(f.get("target_system_id", -1)), n])
			if n == MANUAL_FIGHTERS:
				manual_ok = true
			elif n > 0:
				standing_ok = true
		_report(manual_ok, "manual fleet kept its full %d fighters: %s | standing fleet also present: %s"
			% [MANUAL_FIGHTERS, manual_ok, standing_ok])
		return
	# modules_on / modules_off
	var my_stations := 0
	for st in _state.get("stations", []):
		if int(st.get("owner_id", -1)) == _my_id:
			my_stations += 1
	var my_patrols := 0
	for f in _state.get("fleets", []):
		if int(f.get("owner_id", -1)) == _my_id and f.get("is_patrol", false):
			my_patrols += 1
	var rs: Dictionary = _state.get("ruleset", {})
	_log.append("ruleset.stations=%s ruleset.patrols=%s" % [rs.get("stations", "?"), rs.get("patrols", "?")])
	_log.append("own stations=%d own patrol fleets=%d" % [my_stations, my_patrols])
	if _scenario == "modules_on":
		_report(my_stations >= 1 and my_patrols >= 1 and rs.get("stations", false) == true,
			"station built: %s, patrol flying: %s" % [my_stations >= 1, my_patrols >= 1])
	else:
		_report(my_stations == 0 and my_patrols == 0 and rs.get("stations", true) == false
				and rs.get("patrols", true) == false,
			"station suppressed: %s, patrol suppressed: %s, ruleset reports off: %s"
			% [my_stations == 0, my_patrols == 0,
			   rs.get("stations", true) == false and rs.get("patrols", true) == false])

## Is the human↔FORTRESS alliance active in OUR personalised state? (AL-28: we are a party, so we see it.)
func _human_fortress_alliance_active() -> bool:
	for al in _state.get("alliances", []):
		if int(al.get("partner_id", -1)) == FORTRESS_SLOT and str(al.get("status", "")) == "active":
			return true
	return false


var _tel_seen := false
var _tel_ok := false
var _evaluated := false
## AI-80 — the sole claim: the FORTRESS AI ACCEPTED the human offer on the server (the alliance went
## active, i.e. its approval ran through the heuristic _evaluate_incoming_offer). Loyalty is al69_test.gd.
func _evaluate_diplomacy() -> void:
	if _evaluated:
		return
	_evaluated = true
	var accepted: bool = _alliance_turn >= 0
	# ⚠ Ungeprueft ist ein FEHLSCHLAG, nicht ein stilles Bestehen: taucht die eigene Verhandlung nie im
	# personalisierten Zustand auf, hat dieser Riegel nichts geprueft und darf nicht gruen melden.
	if not _tel_seen:
		_log.append("never saw our own negotiation — the telemetry check ran on NOTHING")
	accepted = accepted and _tel_seen and _tel_ok
	if accepted:
		_log.append("FORTRESS accepted the human offer — alliance active at turn %d" % _alliance_turn)
	else:
		_log.append("FORTRESS did not accept within %d turns (game over=%s, human eliminated=%s)"
			% [_turns_played, _game_over, _eliminated])
	_report(accepted,
		"heuristic FORTRESS accepted a human alliance offer on the server path: %s (%d turns)"
		% [accepted, _turns_played])


func _report(ok: bool, detail: String) -> void:
	for l in _log:
		print("[mp]   ", l)
	print("[mp] RESULT %s — %s — %s" % ["PASS" if ok else "FAIL", _scenario, detail])
	_phase = "done"

# ── helpers ───────────────────────────────────────────────────────────────────
func _system_pos(sid: int) -> Vector2:
	for s in _state.get("systems", []):
		if int(s.get("system_id", -1)) == sid:
			return Vector2(float(s.get("position_x", 0.0)), float(s.get("position_y", 0.0)))
	return Vector2.ZERO

## A spot within MAX_SYSTEM_DISTANCE of home but at least MIN_SYSTEM_DISTANCE from every system.
func _free_station_position() -> Vector2:
	var home: Vector2 = _system_pos(_home_id)
	for angle in range(0, 360, 15):
		for r in [150.0, 180.0, 210.0]:
			var p: Vector2 = home + Vector2(r, 0).rotated(deg_to_rad(angle))
			var ok := true
			for s in _state.get("systems", []):
				var sp := Vector2(float(s.get("position_x", 0.0)), float(s.get("position_y", 0.0)))
				if p.distance_to(sp) < UniverseGenerator.MIN_SYSTEM_DISTANCE + 20.0:
					ok = false
					break
			if ok:
				return p
	return Vector2.INF

## Two nearest systems I do not own (targets for the standing/manual comparison).
func _two_other_systems() -> Array:
	var home: Vector2 = _system_pos(_home_id)
	var cands: Array = []
	for s in _state.get("systems", []):
		if int(s.get("owner_id", -2)) == _my_id:
			continue
		var sp := Vector2(float(s.get("position_x", 0.0)), float(s.get("position_y", 0.0)))
		cands.append({"id": int(s.get("system_id", -1)), "d": home.distance_to(sp)})
	# FARTHEST first: a neighbour one hop away is reached within the same turn, so the fleet would
	# already have landed by the time the resolved state arrives and there would be nothing to observe.
	cands.sort_custom(func(a, b): return a["d"] > b["d"])
	var out: Array = []
	for c in cands.slice(0, 2):
		out.append(c["id"])
	return out
