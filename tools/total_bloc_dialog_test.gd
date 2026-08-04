extends SceneTree

## ToDo #134 — the human notice when the bloc becomes total, driven through the REAL scene.
##
## What it can prove headless: that the dialog appears exactly once, at the right moment, that it is
## suppressed where there is nothing to decide, that "leave" really puts the player's pacts under notice
## bloc-wide, and that "stay" changes nothing. What it cannot prove is how any of it LOOKS — that stays a
## playtest, like every other visual check in this project.
##
## Run: godot --headless --script res://tools/total_bloc_dialog_test.gd

var _fails: Array[String] = []


func _init() -> void:
	await _check_dialog_appears_once_and_only_when_there_is_a_choice()
	await _check_leave_puts_every_own_pact_under_notice()
	if _fails.is_empty():
		print("[tbloc] RESULT PASS — the notice appears once, is gated, and leaving is bloc-wide")
		quit(0)
		return
	for f in _fails:
		print("[tbloc] FAIL — %s" % f)
	print("[tbloc] RESULT FAIL")
	quit(1)


## ⚠ `player_count` is set AFTER the start, not before: _on_start_game_pressed() overwrites it from the
## setup, so a fixture that assigns it first quietly gets four players and no total bloc — which is how
## the first run of this test failed while the production code was correct.
func _start_game(n: int = 2):
	var game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	for i in range(6):
		await process_frame
	game.system_count = 12
	game._on_start_game_pressed()
	for i in range(12):
		await process_frame
	game.player_count = n
	# Two humans, so the notice is not suppressed as an AI turn.
	for p in game.players:
		p.is_ai = false
	game.current_player = 0
	game.current_turn = 30
	game.game_allied_victory = true
	game.alliances = [{"id": "al_0", "player_a": 0, "player_b": 1, "status": "active",
		"formed_turn": 2, "notice_rounds": 3, "terminated_by": -1, "termination_turn": -1}]
	return game


func _check_dialog_appears_once_and_only_when_there_is_a_choice() -> void:
	var game = await _start_game()
	if game.systems.is_empty():
		_fails.append("no game started — the run proves nothing")
		game.free()
		return
	game._update_total_bloc_state()
	if not game._bloc_total_panel.visible:
		_fails.append("the notice did not appear although the bloc holds every survivor")
	# ⚠ Once, not every turn. A dialog that returns each round is the kind of thing players click away
	# without reading, which would defeat the point of asking at all.
	game._on_bloc_total_stay_pressed()
	game.current_turn += 1
	game._update_total_bloc_state()
	if game._bloc_total_panel.visible:
		_fails.append("the notice came back a turn later — it must be shown once per occurrence")
	# Staying must change nothing about the pact.
	if str(game.alliances[0]["status"]) != "active":
		_fails.append("'stay in' altered the pact — status %s" % str(game.alliances[0]["status"]))

	# ⚠ Gate: if I am already serving notice there is no shared win left for me to opt out of.
	#
	# The fixture has to be a TRIO, and the counter-check is what showed why: in a pair, my own notice drops
	# me out of the intact bloc, so it stops being total and the dialog is suppressed for that reason
	# instead — removing the gate changed nothing and the assertion proved nothing. Here p1 and p2 have
	# given notice to each other while both keep active pacts with p0, so the bloc is still connected and
	# still total, and only the gate can keep the dialog away from p1.
	var g2 = await _start_game(3)
	g2.current_player = 1
	g2.alliances = [
		{"id": "al_0", "player_a": 0, "player_b": 1, "status": "active", "formed_turn": 2},
		{"id": "al_1", "player_a": 0, "player_b": 2, "status": "active", "formed_turn": 2},
		{"id": "al_2", "player_a": 1, "player_b": 2, "status": "terminating", "formed_turn": 2,
			"terminated_by": 1}]
	g2._update_total_bloc_state()
	if g2._total_bloc_since < 0:
		_fails.append("control failed — this board is not total, so the gate below proves nothing")
	if g2._bloc_total_panel.visible:
		_fails.append("the notice appeared although p1 is already serving notice — there is no shared "
			+ "win left for p1 to opt out of")
	# ⚠ Control: while a third player is still alive the bloc is not total and nothing is shown.
	var g3 = await _start_game(3)   # a third player is alive, so the bloc is not total
	g3._update_total_bloc_state()
	if g3._bloc_total_panel.visible:
		_fails.append("the notice appeared although the bloc does not hold everyone")
	game.free()
	g2.free()
	g3.free()


func _check_leave_puts_every_own_pact_under_notice() -> void:
	var game = await _start_game(3)
	if game.systems.is_empty():
		_fails.append("no game started for the leave check")
		game.free()
		return
	# A trio, so "bloc-wide" is a real claim: leaving must touch BOTH of p0's pacts, not just one.
	game.alliances = [
		{"id": "al_0", "player_a": 0, "player_b": 1, "status": "active", "formed_turn": 2,
			"notice_rounds": 3, "terminated_by": -1, "termination_turn": -1},
		{"id": "al_1", "player_a": 0, "player_b": 2, "status": "active", "formed_turn": 2,
			"notice_rounds": 3, "terminated_by": -1, "termination_turn": -1},
		{"id": "al_2", "player_a": 1, "player_b": 2, "status": "active", "formed_turn": 2,
			"notice_rounds": 3, "terminated_by": -1, "termination_turn": -1}]
	game._on_bloc_total_leave_pressed()
	for al in game.alliances:
		var mine: bool = int(al["player_a"]) == 0 or int(al["player_b"]) == 0
		var st := str(al["status"])
		if mine and st != "terminating":
			_fails.append("leaving left my own pact %s untouched (%s) — it is bloc-wide" % [al["id"], st])
		# ⚠ ...and it must NOT touch the pact between the two who stayed: leaving removes YOU, it does not
		# dissolve their alliance. That is the whole correction behind #132/#134.
		if not mine and st != "active":
			_fails.append("leaving also ended the pact between the others (%s) — it must not" % al["id"])
	game.free()
