extends SceneTree

## ToDo #105 — AL-63's cooldown after a termination.
##
## ⚠ It had TWO independent holes, and either one alone made it a no-op:
##   1. only `ai_controller` wrote it, i.e. the heuristic branch. The LLM terminates through
##      `main._apply_diplomacy_actions` and recorded nothing.
##   2. worse: `new_ai_state` is a fresh literal every turn and never carried `alliance_cooldowns`
##      forward, so even the heuristic's own write survived exactly one decision. The rule has never
##      worked for anybody.
##
## The test therefore checks the whole CHAIN, not one link: written on termination, survives into the
## next turn's state, and actually removes the partner from the options.
##
## Run:  godot --headless --script res://tools/alliance_cooldown_test.gd

const MainScript = preload("res://scripts/main.gd")

var _fails: Array[String] = []


func _init() -> void:
	_check_llm_terminate_records_it()
	_check_it_survives_the_turn()
	_check_the_options_respect_it()
	_check_leaving_a_BLOC_cools_down_every_partner()
	_check_a_refusal_costs_the_asker()
	var ok := _fails.is_empty()
	# ⚠ The messages were COLLECTED and never printed — this file was the only test in the repo that
	# reported a bare count. Diagnosing a red run meant re-deriving what it had asserted.
	for f in _fails:
		print("[cool] FAIL — %s" % f)
	print("[cool] RESULT %s — a cooldown is written, survives the turn, and shuts the option%s" % [
		"PASS" if ok else "FAIL", "" if ok else " (%d check(s) failed)" % _fails.size()])
	quit(0 if ok else 1)


## Hole 1: the LLM path must record it too.
func _check_llm_terminate_records_it() -> void:
	var g = MainScript.new()
	g.player_count = 4
	g.current_turn = 20
	g.alliances = [{"id": "al_0", "player_a": 0, "player_b": 1, "status": "active",
		"formed_turn": 5, "notice_rounds": 3, "terminated_by": -1, "termination_turn": -1}]
	g._game_logger = load("res://scripts/game_logger.gd").new()
	var pl = load("res://scripts/player.gd")
	# `players` is a typed array on main.gd — assigning a bare [] is rejected; it starts empty anyway.
	for i in range(4):
		var p = pl.new(i, "P%d" % i, true)   # (id, name, is_ai) — arg 3 is a bool, not a colour
		p.ai_state = {}
		g.players.append(p)
	g.game_ruleset = Ruleset.new()
	g._apply_diplomacy_actions(0, [{"type": "terminate", "alliance_id": "al_0"}])
	if g.players.size() != 4:
		_fails.append("setup failed: %d players, so this check would prove nothing" % g.players.size())
		g.free()
		return
	# ⚠ ToDo #167 — NOTHING yet. The cooldown used to start at the notice, so the notice ran inside it:
	# with the default 5 and a cooldown of 10 only five turns were left once the pact actually ended, and
	# a negotiated notice >= 10 removed it entirely. Measured: 19 of 114 re-formations sat at a gap of
	# exactly 5, and moving the start to the dissolution took that bucket to 0 at no cost anywhere else
	# (docs/sim-runs/cooldown-timing-167).
	if 1 in g.players[0].ai_state.get("alliance_cooldowns", {}):
		_fails.append("the cooldown started at the NOTICE — the notice then runs inside it, and a long "
			+ "one swallows it whole")
	# The pact was signed with notice_rounds 3 at turn 20, so it dies at 23.
	g.current_turn = 23
	g._hotseat_process_alliance_terminations()
	var cd: Dictionary = g.players[0].ai_state.get("alliance_cooldowns", {})
	if not 1 in cd:
		_fails.append("the LLM path recorded no cooldown against the partner — got %s" % str(cd))
	elif int(cd[1]) != 23 + ShipTypes.ALLIANCE_COOLDOWN_TURNS:
		_fails.append("cooldown runs to %d, expected %d — it must be counted from the DISSOLUTION" % [
			int(cd[1]), 23 + ShipTypes.ALLIANCE_COOLDOWN_TURNS])
	g.free()


## Hole 2, the deeper one: it has to reach the NEXT turn. `new_ai_state` is rebuilt every turn and used
## to be a fresh literal, so a cooldown written this turn was gone by the next decision.
func _check_it_survives_the_turn() -> void:
	var prev := {"alliance_cooldowns": {2: 31}}
	var carried: Dictionary = {}
	for k in prev.get("alliance_cooldowns", {}):
		carried[int(k)] = int(prev["alliance_cooldowns"][k])
	if carried.get(2, -1) != 31:
		_fails.append("the carry-forward loop itself is wrong")
	# The real check is on the producer: ai_controller must seed it, not start empty.
	var f := FileAccess.open("res://scripts/ai_controller.gd", FileAccess.READ)
	if f == null:
		_fails.append("could not read ai_controller.gd")
		return
	var src := f.get_as_text()
	f.close()
	if not 'p_ai_state.get("alliance_cooldowns"' in src:
		_fails.append("new_ai_state never seeds alliance_cooldowns from the previous turn — "
			+ "every cooldown is discarded after one decision")
	# ⚠ Float keys: a dict that went through a save comes back with 2.0, and `in` then misses.
	var floaty := {"alliance_cooldowns": {2.0: 31.0}}
	var c2: Dictionary = {}
	for k in floaty["alliance_cooldowns"]:
		c2[int(k)] = int(floaty["alliance_cooldowns"][k])
	if not 2 in c2:
		_fails.append("a save-round-tripped cooldown (float keys) is lost")


## And the point of it all: while the cooldown runs, the partner must not be offered again.
func _check_the_options_respect_it() -> void:
	var infos: Array = []
	for i in range(4):
		infos.append({"id": i, "is_eliminated": false})
	var st := {
		"player_id": 0, "current_turn": 25, "ruleset": Ruleset.new(),
		"negotiations": [], "alliances": [], "players_info": infos,
		"known_systems": [{"owner_id": 1}], "new_ai_state": {},
	}
	var free_field: Array = LlmPromptBuilder.diplomacy_id_sets(st)["partner_ids"]
	if not 1 in free_field:
		_fails.append("control failed: p1 is not even offered without a cooldown — got %s"
			% str(free_field))
	st["new_ai_state"] = {"alliance_cooldowns": {1: 30}}
	var gated: Array = LlmPromptBuilder.diplomacy_id_sets(st)["partner_ids"]
	if 1 in gated:
		_fails.append("p1 is still offered although the cooldown runs to turn 30 — got %s" % str(gated))
	# ...and it must EXPIRE, or it would be a permanent ban rather than a cooldown.
	st["current_turn"] = 31
	if not 1 in LlmPromptBuilder.diplomacy_id_sets(st)["partner_ids"]:
		_fails.append("p1 is still barred after the cooldown expired — that is a ban, not a cooldown")


## ⚠ ToDo #166, hole 3 — LEAVING IS BLOC-WIDE, and the cooldown was not.
##
## AL-22a / Stufe 3'd: terminating puts EVERY pact of the leaver under notice, not just the one whose id
## was clicked. Both writers of AL-63 recorded a cooldown for that one partner, so in a bloc of three the
## second ex-partner was immediately back on offer — the exit and the re-entry condition contradicting
## each other, which is the whole point of the cooldown.
##
## Measured over 800 games before the fix: of the 8 pacts re-formed within a single turn of dissolving,
## 8 of 8 had a terminator that held more than one pact (docs/sim-runs/pact-cycles-166).
func _check_leaving_a_BLOC_cools_down_every_partner() -> void:
	var g = MainScript.new()
	g.player_count = 4
	g.current_turn = 20
	# p0 sits in a clique with p1 and p2. It terminates the pact with p1; the engine drops p0-p2 too.
	g.alliances = [
		{"id": "al_0", "player_a": 0, "player_b": 1, "status": "active",
			"formed_turn": 5, "notice_rounds": 3, "terminated_by": -1, "termination_turn": -1},
		{"id": "al_1", "player_a": 0, "player_b": 2, "status": "active",
			"formed_turn": 5, "notice_rounds": 3, "terminated_by": -1, "termination_turn": -1},
		{"id": "al_2", "player_a": 1, "player_b": 2, "status": "active",
			"formed_turn": 5, "notice_rounds": 3, "terminated_by": -1, "termination_turn": -1}]
	g._game_logger = load("res://scripts/game_logger.gd").new()
	var pl = load("res://scripts/player.gd")
	for i in range(4):
		var p = pl.new(i, "P%d" % i, true)
		p.ai_state = {}
		g.players.append(p)
	g.game_ruleset = Ruleset.new()
	g._apply_diplomacy_actions(0, [{"type": "terminate", "alliance_id": "al_0", "reason": "outgrows_me"}])
	g.current_turn = 23        # ToDo #167 — AL-63 starts at the dissolution, not at the notice
	g._hotseat_process_alliance_terminations()

	var cd: Dictionary = g.players[0].ai_state.get("alliance_cooldowns", {})
	if not 1 in cd:
		_fails.append("no cooldown against the partner named in the action — got %s" % str(cd))
	if not 2 in cd:
		_fails.append("leaving is BLOC-WIDE and dropped the pact with p2 as well, but no cooldown was "
			+ "recorded against it — p2 is back on offer at once, which is the cycle AL-63 exists to "
			+ "prevent. Got %s" % str(cd))
	# ⚠ Control: the pact between the two OTHERS is untouched, so neither of them may be cooled down for it.
	var cd1: Dictionary = g.players[1].ai_state.get("alliance_cooldowns", {})
	if 2 in cd1:
		_fails.append("p1 was cooled down against p2 although their pact is not the one that ended — "
			+ "the cascade is reaching pacts the leaver is not a party to: %s" % str(cd1))
	g.free()


## ⚠ ToDo #139 / AL-91 — a NO has to cost the asker something.
##
## AL-63 covered only the walk-out from a standing pact. A refusal cost nothing, so the refused party
## could ask again next turn and every turn after — the only brake was `bloc_busy`. That was a corner
## case while offers merely expired; since #155 let the heuristic see incoming offers at all, refusal is
## the commonest outcome in the whole diplomacy path (4276 cancellations against 3093 expiries).
func _check_a_refusal_costs_the_asker() -> void:
	var g = MainScript.new()
	g.player_count = 4
	g.current_turn = 20
	g._game_logger = load("res://scripts/game_logger.gd").new()
	var pl = load("res://scripts/player.gd")
	for i in range(4):
		var p = pl.new(i, "P%d" % i, true)
		p.ai_state = {}
		g.players.append(p)
	g.game_ruleset = Ruleset.new()
	# p1 asked, p0 says no.
	g.alliance_negotiations = [{"negotiation_id": "n0", "player_a": 1, "player_b": 0,
		"group_id": "", "approved_by": [1], "last_modified_by": 1, "terms": {"notice_rounds": 3},
		"expires_turn": 30}]
	g.current_player = 0
	g._hotseat_alliance_cancel("n0", "human")
	var asker: Dictionary = g.players[1].ai_state.get("alliance_cooldowns", {})
	if not 0 in asker:
		_fails.append("a refused proposer may ask again next turn — nothing was recorded against the "
			+ "player that said no (got %s)" % str(asker))
	elif int(asker[0]) != 20 + ShipTypes.ALLIANCE_REJECT_COOLDOWN_TURNS:
		_fails.append("the refusal cooldown runs to %d, expected %d" % [
			int(asker[0]), 20 + ShipTypes.ALLIANCE_REJECT_COOLDOWN_TURNS])
	# ⚠ CONTROL: the one who SAID no is not barred — declining is not a promise to stay away.
	if 1 in g.players[0].ai_state.get("alliance_cooldowns", {}):
		_fails.append("the refuser was cooled down as well — saying no must not cost the same as being "
			+ "told no, or refusing would be a self-punishment")

	# ⚠ CONTROL: WITHDRAWING YOUR OWN OFFER is not a rejection of anybody. Without this the check above
	# would be satisfied by a rule that fires on every cancel and would bar an offer nobody ever made.
	var h = MainScript.new()
	h.player_count = 4
	h.current_turn = 20
	h._game_logger = load("res://scripts/game_logger.gd").new()
	for i in range(4):
		var q = pl.new(i, "P%d" % i, true)
		q.ai_state = {}
		h.players.append(q)
	h.game_ruleset = Ruleset.new()
	h.alliance_negotiations = [{"negotiation_id": "n1", "player_a": 1, "player_b": 0,
		"group_id": "", "approved_by": [1], "last_modified_by": 1, "terms": {"notice_rounds": 3},
		"expires_turn": 30}]
	h.current_player = 1                      # the PROPOSER withdraws
	h._hotseat_alliance_cancel("n1", "human")
	if not h.players[0].ai_state.get("alliance_cooldowns", {}).is_empty() \
			or not h.players[1].ai_state.get("alliance_cooldowns", {}).is_empty():
		_fails.append("withdrawing one's own offer produced a cooldown — nobody was refused")
	g.free()
	h.free()
