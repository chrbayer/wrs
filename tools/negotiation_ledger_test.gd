extends SceneTree

## FUT-49 / ToDo #154 — THE NEGOTIATION LEDGER MUST CLOSE.
##
## Every `negotiation_started` shall be followed by exactly ONE terminal event — formed, cancelled,
## negotiation_expired, negotiation_obsolete, negotiation_dropped or formation_failed — unless the
## negotiation is still open when the game ends.
##
## ⚠ Why this is a test and not a nicety: 8589 of 9890 negotiations in one measured run (87 %) simply
## stopped appearing in the log. Expiry filtered the list without a word, and cancelling a GROUP logged
## only the pair the player clicked while its siblings vanished. The cost was not cosmetic — ToDo #153 set
## out to find why blocs never form, and could establish who BLOCKS an admission but never whether
## admissions CONCLUDE, because the conclusion was the unlogged part. A funnel with an unobservable last
## step cannot answer the only question worth asking about it.
##
## ⚠ The ledger must not OVER-close either: a pair reported as `cancelled` must not also appear as
## `negotiation_dropped` when its group is torn down. That is asserted here too, because the obvious fix
## for the hole (log every removal) produces exactly that double count.
##
## Run: godot --headless --script res://tools/negotiation_ledger_test.gd

const TERMINAL := ["formed", "cancelled", "negotiation_expired", "negotiation_obsolete",
	"negotiation_dropped", "formation_failed"]

var _fails: Array[String] = []


func _init() -> void:
	var game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	for i in range(6):
		await process_frame

	game._game_logger.enabled = true
	game._game_logger.log_level = game._game_logger.LOG_FULL
	await _scenario_expiry(game)
	await _scenario_group_cancel(game)
	await _scenario_refusal_says_why(game)
	await _scenario_termination_says_why(game)

	if _fails.is_empty():
		print("[nledger] RESULT PASS — every negotiation ends with exactly one recorded outcome")
		quit(0)
		return
	for f in _fails:
		print("[nledger] FAIL — %s" % f)
	print("[nledger] RESULT FAIL")
	quit(1)


## An offer nobody answers. This is the ORDINARY case, and it was the unlogged one.
func _scenario_expiry(game) -> void:
	var log_before: int = _events(game).size()
	game.current_player = 0
	game._hotseat_alliance_negotiate(1, AllianceRules.make_terms(3, 0, 0, 0, 0, 0))
	await process_frame
	if _count(game, "negotiation_started", log_before) == 0:
		_fails.append("no negotiation was opened at all — the fixture proves nothing")
		return
	# Age it past its expiry and run the sweep the turn change runs.
	for neg in game.alliance_negotiations:
		neg["expires_turn"] = game.current_turn
	game._hotseat_process_alliance_expirations()
	await process_frame
	if _count(game, "negotiation_expired", log_before) == 0:
		_fails.append("a negotiation expired and left NO record — this is 87 % of all of them")
	_check_ledger(game, log_before, "expiry")


## Cancelling one pair of a group ends the admission. Every pair of it needs its own outcome, and the
## clicked pair needs exactly one.
func _scenario_group_cancel(game) -> void:
	var log_before: int = _events(game).size()
	game.alliances = [{"id": "a0", "player_a": 1, "player_b": 2, "status": "active",
		"formed_turn": 1, "notice_turns": 3, "approved_by": [1, 2]}]
	game.current_player = 0
	game._hotseat_alliance_negotiate(1, AllianceRules.make_terms(3, 0, 0, 0, 0, 0))          # joining the {1,2} bloc opens one pair per member
	await process_frame
	var started: int = _count(game, "negotiation_started", log_before)
	if started < 2:
		_fails.append("admission into a two-member bloc opened %d negotiation(s), not one per member — "
			% started + "the group case is not being exercised")
		return
	var first: String = str(game.alliance_negotiations[0]["negotiation_id"])
	game.current_player = 0
	game._hotseat_alliance_cancel(first)
	await process_frame
	_check_ledger(game, log_before, "group cancel")


## ⚠ ToDo #159 / AL-83 — a DISSOLUTION must record why, the same way a negotiation records how it ended.
##
## The heuristic knows a token (`outgrows_me`, `fenced_me_in`, …) and used to drop it on the floor. Both
## handlers now take `reason` as a MANDATORY parameter across seven call sites: with a default, the one
## site that owns a token could have gone on passing nothing while everything still compiled — AL-79
## exactly. The human paths are asserted too, because "human" against a rule token is the distinction that
## makes the log readable at all.
func _scenario_termination_says_why(game) -> void:
	var log_before: int = _events(game).size()
	game.alliances = [{"id": "t0", "player_a": 0, "player_b": 1, "status": "active",
		"formed_turn": 1, "notice_rounds": 3, "terminated_by": -1, "termination_turn": -1}]
	game.current_player = 0
	game._hotseat_alliance_terminate("t0", "outgrows_me")
	await process_frame
	var seen := ""
	var count := 0
	for ev in _events(game).slice(log_before):
		if str(ev.get("event", "")) == "terminate_initiated":
			count += 1
			seen = str(ev.get("reason", ""))
	if count == 0:
		_fails.append("no terminate_initiated was logged at all — the fixture proves nothing")
		return
	if seen != "outgrows_me":
		_fails.append("the dissolution recorded reason '%s', not the token the rule produced — the log "
			% seen + "says that a pact ended and never why (AL-83)")

	# ...and a human termination is distinguishable from a rule firing.
	var log_h: int = _events(game).size()
	game.alliances = [{"id": "t1", "player_a": 0, "player_b": 1, "status": "active",
		"formed_turn": 1, "notice_rounds": 3, "terminated_by": -1, "termination_turn": -1}]
	game.current_player = 0
	game._do_alliance_terminate("t1")
	await process_frame
	var h_seen := ""
	for ev2 in _events(game).slice(log_h):
		if str(ev2.get("event", "")) == "terminate_initiated":
			h_seen = str(ev2.get("reason", ""))
	if h_seen != "human":
		_fails.append("a human termination recorded '%s' instead of 'human' — rule tokens and player "
			% h_seen + "decisions are indistinguishable in the log")


## The assertion itself: starts == terminal events, one each, none twice.
func _check_ledger(game, from_index: int, tag: String) -> void:
	var started: Dictionary = {}
	var ended: Dictionary = {}
	for ev in _events(game).slice(from_index):
		var nid: String = str(ev.get("negotiation_id", ""))
		if nid == "":
			continue
		var e: String = str(ev.get("event", ""))
		if e == "negotiation_started":
			started[nid] = true
		elif e in TERMINAL:
			ended[nid] = int(ended.get(nid, 0)) + 1
	var still_open: Dictionary = {}
	for n in game.alliance_negotiations:
		still_open[str(n.get("negotiation_id", ""))] = true
	for nid in started:
		var n_end: int = int(ended.get(nid, 0))
		if n_end == 0 and not still_open.has(nid):
			_fails.append("%s — negotiation %s is gone from the list with no terminal event" % [tag, nid])
		elif n_end > 1:
			_fails.append("%s — negotiation %s carries %d terminal events; the ledger over-closes"
				% [tag, nid, n_end])


func _events(game) -> Array:
	var out: Array = []
	for ev in game._game_logger._events:
		if str(ev.get("type", "")) == "alliance_event":
			out.append(ev)
	return out


func _count(game, event: String, from_index: int) -> int:
	var n := 0
	for ev in _events(game).slice(from_index):
		if str(ev.get("event", "")) == event:
			n += 1
	return n


## ⚠ ToDo #172 — eine ABLEHNUNG muss sagen, WORAN sie liegt.
##
## `_offer_refusal_reason` war ein `bool`, also war die häufigste Handlung im ganzen Diplomatiepfad im Log
## unsichtbar. Am gemischten Tisch (`docs/sim-runs/mixed-table-171`) verwarf allein AI-70 — Zahlung im
## Term — **51,9 %** aller LLM-Angebote, und `games.jsonl` verlor kein Wort darüber: `negotiation_blocked`
## meldete nur `bloc_busy`. Dieselbe Reparatur wie AL-83 für die Kündigung, eine Ebene früher.
func _scenario_refusal_says_why(game) -> void:
	var log_before: int = _events(game).size()
	game.alliance_negotiations = [{"negotiation_id": "r0", "player_a": 1, "player_b": 0,
		"group_id": "", "approved_by": [1], "last_modified_by": 1,
		"terms": {"notice_rounds": 3}, "expires_turn": 40}]
	game.current_player = 0
	game._hotseat_alliance_cancel("r0", "pays_ships")
	await process_frame
	var seen := ""
	for ev in _events(game).slice(log_before):
		if str(ev.get("event", "")) == "cancelled":
			seen = str(ev.get("reason", ""))
	if seen != "pays_ships":
		_fails.append("die Ablehnung wurde mit Grund '%s' protokolliert, erwartet 'pays_ships' — eine "
			% seen + "Regel, die die Hälfte aller Angebote verwirft, darf im Log nicht fehlen")

	# ⚠ KONTROLLE: der Mensch ist vom Regel-Token unterscheidbar, sonst ist der Trichter nicht lesbar.
	var log_h: int = _events(game).size()
	game.alliance_negotiations = [{"negotiation_id": "r1", "player_a": 1, "player_b": 0,
		"group_id": "", "approved_by": [1], "last_modified_by": 1,
		"terms": {"notice_rounds": 3}, "expires_turn": 40}]
	game.current_player = 0
	game._do_alliance_cancel("r1")
	await process_frame
	var h := ""
	for ev2 in _events(game).slice(log_h):
		if str(ev2.get("event", "")) == "cancelled":
			h = str(ev2.get("reason", ""))
	if h != "human":
		_fails.append("eine menschliche Ablehnung wurde als '%s' protokolliert statt 'human'" % h)
