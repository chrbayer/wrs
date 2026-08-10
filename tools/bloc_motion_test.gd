extends SceneTree

## FUT-49 §7.10 / Stufe 3′f + 3′g — the two COLLECTIVE acts of a bloc.
##
## Expulsion and the notice amendment share one mechanism because they share one shape: a single
## proposal, N approvals. They differ only in who votes (the target has no say in its own expulsion) and
## in what carrying it does.
##
## ⚠ The check that matters most is that expulsion serves the NOTICE PERIOD. Without it a bloc could
## vote somebody out and attack in the same turn — an expulsion would be a licence for a first strike
## rather than a decision with a price.
##
## Run:  godot --headless --script res://tools/bloc_motion_test.gd

const MainScript = preload("res://scripts/main.gd")

var _fails: Array[String] = []


func _init() -> void:
	_check_expulsion_needs_everyone_but_the_target()
	_check_expulsion_serves_notice_and_flips_vision()
	_check_one_refusal_kills_the_motion()
	_check_notice_amendment_writes_every_pact()
	_check_notice_actually_dissolves()
	_check_simulation_runs_the_notice()
	_check_simulation_sets_the_victory_condition()
	var ok := _fails.is_empty()
	print("[motion] RESULT %s — collective acts are unanimous, and notice periods really elapse%s" % [
		"PASS" if ok else "FAIL", "" if ok else " (%d check(s) failed)" % _fails.size()])
	quit(0 if ok else 1)


## The target does not vote on its own expulsion — that is the whole point of the act. Everyone else does.
func _check_expulsion_needs_everyone_but_the_target() -> void:
	var g = _clique3()
	g.current_player = 0
	g._hotseat_bloc_motion("expel", 2, 0)
	if g.bloc_motions.size() != 1:
		_fails.append("tabling an expulsion produced %d motion(s)" % g.bloc_motions.size())
		g.free()
		return
	# p0 proposed and thereby approved; p1 has not, so nothing may have happened yet.
	for al in g.alliances:
		if str(al["status"]) != "active":
			_fails.append("a pact changed on the proposer's vote alone")
	# The TARGET must not be able to carry it — nor to block it by approving.
	g.current_player = 2
	g._hotseat_bloc_motion_approve(g.bloc_motions[0]["motion_id"])
	if g.bloc_motions.is_empty():
		_fails.append("the target's own approval carried its expulsion")
	g.current_player = 1
	g._hotseat_bloc_motion_approve(g.bloc_motions[0]["motion_id"])
	if not g.bloc_motions.is_empty():
		_fails.append("the motion survived unanimous approval by the others")
	g.free()


## Expulsion runs the notice period, and AL-23b's asymmetry falls out of `terminated_by`: the expelling
## bloc loses sight of the target at once, the target keeps sight of the bloc.
func _check_expulsion_serves_notice_and_flips_vision() -> void:
	var g = _clique3()
	_expel(g, 2)
	for al in g.alliances:
		var involves_2: bool = int(al["player_a"]) == 2 or int(al["player_b"]) == 2
		var want := "terminating" if involves_2 else "active"
		if str(al["status"]) != want:
			_fails.append("pact %s is '%s', expected '%s' after the expulsion" % [
				al["id"], al["status"], want])
	# ⚠ Still BOUND during the notice: no first strike.
	if not g._are_allied(0, 2) or not g._are_allied(1, 2):
		_fails.append("the expelled player stopped being bound at once — expulsion enables a first strike")
	# Vision: the expellers lose it, the expelled keeps it.
	if 2 in g._get_vision_ally_ids(0) or 2 in g._get_vision_ally_ids(1):
		_fails.append("the expelling bloc still sees the target")
	if not (0 in g._get_vision_ally_ids(2)) or not (1 in g._get_vision_ally_ids(2)):
		_fails.append("the expelled player lost sight of the bloc — the asymmetry is inverted")
	# And it is out of the chat room at once (§7.12), because the room takes INTACT members only.
	if 2 in AllianceRules.intact_bloc_members(0, g.alliances):
		_fails.append("the expelled player is still in the bloc chat room")
	g.free()


## One "no" ends it, rather than leaving it to hang until it expires.
func _check_one_refusal_kills_the_motion() -> void:
	var g = _clique3()
	g.current_player = 0
	g._hotseat_bloc_motion("expel", 2, 0)
	g.current_player = 1
	g._hotseat_bloc_motion_reject(g.bloc_motions[0]["motion_id"])
	if not g.bloc_motions.is_empty():
		_fails.append("a refusal left the motion standing")
	for al in g.alliances:
		if str(al["status"]) != "active":
			_fails.append("a pact changed although the motion was refused")
	g.free()


## 3′g — the common notice period is amended by the PLENUM and written into every pact at once (AL-01d).
func _check_notice_amendment_writes_every_pact() -> void:
	var g = _clique3()
	g.current_player = 0
	g._hotseat_bloc_motion("notice", -1, 9)
	if AllianceRules.bloc_notice(0, g.alliances) == 9:
		_fails.append("the amendment took effect on the proposer's vote alone")
	g.current_player = 1
	g._hotseat_bloc_motion_approve(g.bloc_motions[0]["motion_id"])
	if AllianceRules.bloc_notice(0, g.alliances) == 9:
		_fails.append("the amendment took effect before everyone had agreed")
	g.current_player = 2
	g._hotseat_bloc_motion_approve(g.bloc_motions[0]["motion_id"])
	for al in g.alliances:
		if int(al["notice_rounds"]) != 9:
			_fails.append("pact %s still carries notice %d — the amendment did not write every pact"
				% [al["id"], int(al["notice_rounds"])])
	g.free()


func _expel(g, target: int) -> void:
	g.current_player = 0
	g._hotseat_bloc_motion("expel", target, 0)
	for voter in [1, 2]:
		if voter == target or g.bloc_motions.is_empty():
			continue
		g.current_player = voter
		g._hotseat_bloc_motion_approve(g.bloc_motions[0]["motion_id"])


## A clique of three, which is the smallest bloc on which "everyone except the target" differs from
## "the other party".
func _clique3():
	var g = MainScript.new()
	g.player_count = 4
	g.current_turn = 12
	g.bloc_motions = []
	g._game_logger = load("res://scripts/game_logger.gd").new()
	g.alliances = []
	for pair in [[0, 1], [0, 2], [1, 2]]:
		g.alliances.append({"id": "al_%d%d" % [pair[0], pair[1]],
			"player_a": pair[0], "player_b": pair[1], "status": "active",
			"formed_turn": 1, "notice_rounds": 3, "terminated_by": -1, "termination_turn": -1})
	return g


## The notice period must actually ELAPSE. AL-23a makes a terminating pact keep binding, so one that never
## dissolves locks two players together for good — they can never fight again.
func _check_notice_actually_dissolves() -> void:
	var g = _clique3()
	g.current_player = 0
	g._hotseat_alliance_terminate("al_01", "human")          # p0 leaves; its pacts get notice 3
	g.current_turn += 2
	g._hotseat_process_alliance_terminations()
	for al in g.alliances:
		if (int(al["player_a"]) == 0 or int(al["player_b"]) == 0) and str(al["status"]) == "dissolved":
			_fails.append("pact %s dissolved BEFORE its notice period elapsed" % al["id"])
	g.current_turn += 2                              # now past termination_turn + notice_rounds
	g._hotseat_process_alliance_terminations()
	for al in g.alliances:
		var mine: bool = int(al["player_a"]) == 0 or int(al["player_b"]) == 0
		if mine and str(al["status"]) != "dissolved":
			_fails.append("pact %s is still '%s' after the notice elapsed" % [al["id"], al["status"]])
		if not mine and str(al["status"]) != "active":
			_fails.append("a pact between the remaining members was dissolved too")
	if g._are_allied(0, 1) or g._are_allied(0, 2):
		_fails.append("the leaver is still bound after dissolution — AL-23a never released it")
	g.free()


## ⚠ A WIRING check, deliberately at source level, because the bug it guards was pure omission: the
## simulation runner never called this processing at all. 49 `terminate_initiated` events across seven
## archived runs produced ZERO dissolutions, so every measured pact stayed "terminating" for ever and the
## two players could never fight again — the stalemates in those runs are an artefact of the harness.
## MP does it in _resolve_turn (AL-32), hotseat in _advance_to_next_player (AL-35); the sim is the third
## caller and simply lacked it.
func _check_simulation_runs_the_notice() -> void:
	var f := FileAccess.open("res://scripts/simulation_runner.gd", FileAccess.READ)
	if f == null:
		_fails.append("could not read simulation_runner.gd")
		return
	var src := f.get_as_text()
	f.close()
	for fn in ["_hotseat_process_alliance_terminations", "_hotseat_process_alliance_expirations"]:
		if not fn in src:
			_fails.append("simulation_runner never calls %s — measured games would keep terminating "
				% fn + "pacts alive for ever, and AL-23a would stop the two ever fighting again")


## ⚠ ToDo #114, and the third wiring omission in the same file. `game_victory_condition` was never set
## from the config, so the game object kept main.gd's default "conquest" while the harness evaluated
## whatever --victory said. The model was told to be the last empire standing; the engine ended the game
## on a production share. A source-level check again, because an omission raises no error — the run
## completes, the numbers look plausible, and the two halves simply disagree about the goal.
func _check_simulation_sets_the_victory_condition() -> void:
	var f := FileAccess.open("res://scripts/simulation_runner.gd", FileAccess.READ)
	if f == null:
		_fails.append("could not read simulation_runner.gd")
		return
	var src := f.get_as_text()
	f.close()
	if not "game.game_victory_condition" in src:
		_fails.append("simulation_runner never sets game_victory_condition — the model would be told "
			+ "'conquest' whatever --victory says, and would play for the wrong goal")
	if not "game.game_allied_victory" in src:
		_fails.append("simulation_runner never sets game_allied_victory")
