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
## A third one of the same family (SC-26): the statistics screen is built on FIRST OPEN, long after
## `_ready()` ran `_apply_touch_ui_scaling()` over the HUD's children — so on a touch device it was
## the one dialog that never scaled with the display's DPI. Lazily built UI misses one-time setup
## passes, whatever the pass is for.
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

	# ── 5. SC-26: the lazily built statistics screen picks up the touch scaling it used to miss.
	#      The factor is forced: headless reports no usable DPI, so at the real 1.0 this check would
	#      pass on a screen that scales and on one that does not, i.e. prove nothing.
	var touch = load("res://scenes/main.tscn").instantiate()
	root.add_child(touch)
	await process_frame
	touch._touch_mode = true
	touch._touch_ui_scaled = true
	touch._ui_scale_forced = 2.0
	touch._ensure_stats_screen()
	var txt_fs: int = touch._stats_text_label.get_theme_font_size("font_size")
	if txt_fs < 30:
		_fail("the statistics text did not scale for touch: font %d at scale 2.0 (unscaled is 19)"
			% txt_fs)
	if touch._stats_chart_fs(15) < 30:
		_fail("the chart's own draw font ignores the touch scale: %d at scale 2.0"
			% touch._stats_chart_fs(15))
	touch.free()

	# Positive control: on a desktop nothing is scaled, or every font would creep up over time.
	var desk = load("res://scenes/main.tscn").instantiate()
	root.add_child(desk)
	await process_frame
	desk._touch_mode = false
	desk._ui_scale_forced = 2.0
	desk._ensure_stats_screen()
	if desk._stats_text_label.get_theme_font_size("font_size") != 19:
		_fail("desktop font was scaled anyway: %d, expected the plain 19"
			% desk._stats_text_label.get_theme_font_size("font_size"))
	if desk._stats_chart_fs(15) != 15:
		_fail("desktop chart font was scaled anyway: %d" % desk._stats_chart_fs(15))
	# SC-26: the dialog is a fraction of the window, clamped at both ends.
	if desk._stats_dialog_size(Vector2(1920, 1080)) != Vector2(1920 * 0.88, 1080 * 0.88):
		_fail("dialog size on 1920x1080 is %s, expected 88%% of it"
			% desk._stats_dialog_size(Vector2(1920, 1080)))
	var huge: Vector2 = desk._stats_dialog_size(Vector2(3840, 2160))
	if huge.x > 1700.0 or huge.y > 1000.0:
		_fail("on a 4K display the dialog is not capped: %s" % huge)
	var tiny: Vector2 = desk._stats_dialog_size(Vector2(640, 400))
	if tiny.x > 640.0 or tiny.y > 400.0:
		_fail("on a small window the dialog is LARGER than the window: %s" % tiny)
	desk.free()

	# ── 6. UI-41: the help screen. It could not be OPENED at all — the chapter buttons were styled
	#      via `theme_override_font_sizes["font_size"]`, an inspector property group and not a
	#      writable dictionary, so the assignment aborted `_on_help_pressed` before it ever set
	#      `visible`. The first check is therefore that it opens; the rest is that it matches the
	#      statistics screen, which is what makes it readable.
	var helper = load("res://scenes/main.tscn").instantiate()
	root.add_child(helper)
	await process_frame
	UiStrings.lang = "de"
	helper.ui_language = "de"
	helper.help_language = "de"
	helper._on_help_pressed()
	await process_frame
	if not helper.help_screen.visible:
		_fail("the help screen did not open at all")
	var chapters: int = helper.help_chapter_list.get_child_count()
	if chapters < 5:
		_fail("the help has %d chapter buttons — the rebuild broke off partway" % chapters)
	elif helper.help_chapter_list.get_child(0).get_theme_font_size("font_size") \
			!= helper.HELP_CHAPTER_FS:
		_fail("help chapter buttons are %d px, expected the statistics tabs' %d"
			% [helper.help_chapter_list.get_child(0).get_theme_font_size("font_size"),
			   helper.HELP_CHAPTER_FS])
	if helper.help_text_label.get_theme_font_size("font_size") != helper.HELP_TEXT_FS:
		_fail("help body text is %d px, expected %d"
			% [helper.help_text_label.get_theme_font_size("font_size"), helper.HELP_TEXT_FS])
	# Same size as the statistics dialog — one screen should not be half the size of its twin.
	var want: Vector2 = helper._stats_dialog_size(helper.get_viewport().get_visible_rect().size)
	if absf(helper.help_screen.size.x - want.x) > 1.0 or absf(helper.help_screen.size.y - want.y) > 1.0:
		_fail("the help dialog is %s, the statistics dialog would be %s"
			% [helper.help_screen.size, want])
	# Every chapter must be clickable — a button whose key vanished would silently show nothing.
	for child in helper.help_chapter_list.get_children():
		if (child as Button).pressed.get_connections().is_empty():
			_fail("help chapter '%s' has no handler" % (child as Button).text)
			break
	helper.free()

	# The chapter buttons are rebuilt on every open, so they miss the one-time touch scaling too.
	var helper_t = load("res://scenes/main.tscn").instantiate()
	root.add_child(helper_t)
	await process_frame
	helper_t._touch_mode = true
	helper_t._touch_ui_scaled = true
	helper_t._ui_scale_forced = 2.0
	helper_t.help_language = "de"
	helper_t._on_help_pressed()
	await process_frame
	if helper_t.help_chapter_list.get_child_count() > 0:
		var fs: int = helper_t.help_chapter_list.get_child(0).get_theme_font_size("font_size")
		if fs < helper_t.HELP_CHAPTER_FS * 2:
			_fail("help chapter buttons did not scale for touch: %d at scale 2.0 (unscaled %d)"
				% [fs, helper_t.HELP_CHAPTER_FS])
	helper_t.free()

	var ok := _fails.is_empty()
	print("[overlay] RESULT %s — modals on top, overlays die with the game, lazy UI scales, help opens%s" % [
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
