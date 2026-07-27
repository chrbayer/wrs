extends SceneTree

## Overlay layering and teardown (UI-40).
##
## Two ways a full-screen overlay can outlive its moment, both reported from a real game:
##   1. It covers a dialog it should be under. The save/load panel is built in `_ready()`, the
##      statistics screen is built lazily on FIRST OPEN — so it is added to the HUD later and, with
##      both in the same CanvasLayer, drew on top of the save dialog. "Quit and save" then put the
##      save panel behind an unrelated screen. Ordering by construction time cannot hold for a
##      lazily built overlay, so the modal claims the top spot when it is shown.
##   2. It survives the game. `_show_setup_screen()` hides the in-game overlays one by one; the
##      statistics screen and the diplomacy panel were never added to that list, so leaving a game
##      with either open left it floating over the main menu.
##
## Unlike the other test tools this one instantiates the REAL scene — layering is a property of the
## node tree, and a hand-built stand-in would prove nothing about it. Headless is enough: node order
## and visibility do not need a rendering device.
##
## Run:  godot --headless --script res://tools/overlay_layer_test.gd

var _fails: Array[String] = []


func _init() -> void:
	var game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	await process_frame

	# ── 1. The lazily built statistics screen starts out ABOVE everything built in _ready(). That is
	#      the precondition of the bug, and asserting it keeps the test honest: if the construction
	#      order ever changes, the check below stops proving anything and this line says so.
	game._ensure_stats_screen()
	game._stats_screen.visible = true
	if game._stats_screen.get_parent() != game._save_load_panel.get_parent():
		_fail("statistics screen and save panel are no longer siblings — this test is checking the "
			+ "wrong thing (layering would now be decided by their CanvasLayers)")
	elif game._stats_screen.get_index() < game._save_load_panel.get_index():
		_fail("precondition gone: the statistics screen no longer starts above the save panel")

	# ── 2. Showing the save dialog must put it on top, whatever was created after it.
	game._show_save_load_panel("save")
	if game._save_load_panel.get_index() < game._stats_screen.get_index():
		_fail("the save dialog is BEHIND the statistics screen (save %d, stats %d)" % [
			game._save_load_panel.get_index(), game._stats_screen.get_index()])
	if not game._save_load_panel.visible:
		_fail("the save dialog did not open at all")

	# ── 3. The exit dialog was never affected because it lives a whole CanvasLayer above the HUD.
	#      That is load-bearing and silent — assert it rather than trusting it.
	if game._exit_panel != null:
		var exit_layer := _canvas_layer_of(game._exit_panel)
		var hud_layer := _canvas_layer_of(game._stats_screen)
		if exit_layer <= hud_layer:
			_fail("the exit dialog is no longer above the HUD layer (exit %d, hud %d) — it now needs "
				% [exit_layer, hud_layer] + "the same top-spot treatment as the save dialog")

	# ── 4. Leaving the game takes every in-game overlay with it.
	game.diplomacy_panel.visible = true
	game._diplomacy_panel_open = true
	game.help_screen.visible = true          # positive control: this one was always in the list
	game._stats_screen.visible = true
	game._show_setup_screen()
	if game._stats_screen.visible:
		_fail("the statistics screen survives into the main menu")
	if game.diplomacy_panel.visible or game._diplomacy_panel_open:
		_fail("the diplomacy panel survives into the main menu (visible=%s, flag=%s)" % [
			game.diplomacy_panel.visible, game._diplomacy_panel_open])
	if game.help_screen.visible:
		_fail("the help screen survives into the main menu — the existing teardown list broke")
	if game._save_load_panel.visible:
		_fail("the save dialog survives into the main menu")
	if not game.setup_screen.visible:
		_fail("the setup screen is not up after _show_setup_screen()")

	var ok := _fails.is_empty()
	print("[overlay] RESULT %s — modals stay on top, in-game overlays do not outlive the game%s" % [
		"PASS" if ok else "FAIL", "" if ok else " (%d check(s) failed)" % _fails.size()])
	quit(0 if ok else 1)


## Layer number of the CanvasLayer a control hangs under (0 when it hangs under none).
func _canvas_layer_of(node: Node) -> int:
	var n := node
	while n != null:
		if n is CanvasLayer:
			return (n as CanvasLayer).layer
		n = n.get_parent()
	return 0


func _fail(msg: String) -> void:
	_fails.append(msg)
	print("[overlay]   FAIL ", msg)
