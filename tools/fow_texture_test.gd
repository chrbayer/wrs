extends SceneTree

## Fog-of-war overlay generation (PERF-01).
##
## The overlay is the union of scan circles, and it used to be computed by testing EVERY pixel of the
## viewport against EVERY scan source: width × height × sources distance tests, over 30 million on a
## 1080p viewport in a mid-game empire. Measured on a real save (35 stars, turn 20) it took **5.3
## seconds per fog update** — and a fog update runs on every player switch, including the AI slots
## whose overlay nobody ever sees. That was the unexplained freeze after pressing "end turn".
##
## A circle meets a scanline in exactly ONE interval, so a row is a handful of `fill_rect` calls.
## Two things have to hold, and the second one is what makes the first safe to keep:
##   1. it is FASTER — the guard below would fail again if per-pixel work returned
##   2. it is EXACTLY the same picture — checked against a brute-force per-pixel reference, which is
##      the old algorithm in miniature. A faster overlay that draws something else is not a fix.
##
## Run:  godot --headless --script res://tools/fow_texture_test.gd

const MainScript = preload("res://scripts/main.gd")

var _fails: Array[String] = []


func _init() -> void:
	var g = MainScript.new()

	# ── 1. Exactness against brute force, on randomised circle sets. The reference is the ORIGINAL
	#      test: `distance_squared_to(center) <= radius_sq`, per pixel.
	seed(4711)
	var w := 220
	var h := 160
	for case_idx in range(12):
		var sources: Array = []
		for i in range(randi_range(1, 5)):
			sources.append({
				"pos": Vector2(randf_range(-40.0, w + 40.0), randf_range(-40.0, h + 40.0)),
				"radius_sq": pow(randf_range(5.0, 90.0), 2.0),
			})
		var diff := 0
		var lit := 0
		for y in range(h):
			# The spans the implementation would fill …
			var covered := {}
			for span in g._scan_row_spans(sources, y, w):
				if span.x > span.y:
					_fail("case %d row %d: inverted span %s" % [case_idx, y, span])
				for x in range(span.x, span.y + 1):
					covered[x] = true
			# … against the per-pixel truth.
			for x in range(w):
				var truth := false
				for s in sources:
					if Vector2(x, y).distance_squared_to(s["pos"]) <= float(s["radius_sq"]):
						truth = true
						break
				if truth:
					lit += 1
				if truth != covered.has(x):
					diff += 1
		if lit == 0:
			_fail("case %d covered no pixel at all — it proves nothing" % case_idx)
		if diff > 0:
			_fail("case %d: %d of %d pixels differ from the per-pixel reference" % [case_idx, diff, w * h])

	# A row that misses every circle yields nothing, and overlapping circles come back MERGED (the
	# merge is what keeps the fill count low; a wrong merge would show up as a difference above).
	if not g._scan_row_spans([{"pos": Vector2(50, 500), "radius_sq": 100.0}], 0, 200).is_empty():
		_fail("a scanline far outside the circle still produced a span")
	var touching: Array = [{"pos": Vector2(50, 0), "radius_sq": 400.0},
		{"pos": Vector2(80, 0), "radius_sq": 400.0}]
	if g._scan_row_spans(touching, 0, 200).size() != 1:
		_fail("two overlapping circles were not merged into one span: %s"
			% [g._scan_row_spans(touching, 0, 200)])
	g.free()

	# ── 2. The guard, on the REAL scene: a mid-game map must not take seconds. The old per-pixel
	#      version needed 5.3 s here; anything near that is the regression this test exists for. The
	#      bound is deliberately loose (a slow machine may be several times slower than this one) —
	#      it discriminates against the algorithm, not against the hardware.
	var game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game.game_started = true
	game.game_fow_enabled = true
	game.current_player = 0
	game.player_count = 2
	var players: Array[Player] = [Player.new(0, "P0"), Player.new(1, "P1")]
	game.players = players
	var sys_list: Array[StarSystem] = []
	seed(99)
	for i in range(35):                       # the size the 5.3 s were measured at
		# The real scene, not StarSystem.new(): a bare instance has none of the scene's child nodes
		# and its _ready() dies on the missing collision shape the moment it enters the tree.
		var s = game.star_system_scene.instantiate() as StarSystem
		s.system_id = i
		s.owner_id = 0 if i % 2 == 0 else 1
		s.position = Vector2(randf_range(0, 1600), randf_range(0, 900))
		s.fighter_count = 10
		s.production_rate = 3
		game.systems_container.add_child(s)
		s.global_position = s.position
		sys_list.append(s)
	game.systems = sys_list
	game.system_memory = {0: {}, 1: {}}
	var t0 := Time.get_ticks_msec()
	game._update_fog_of_war()
	var dt := Time.get_ticks_msec() - t0
	if game.visibility_texture == null:
		_fail("no visibility texture was produced at all — the guard measured nothing")
	elif dt > 1500:
		_fail("the fog update took %d ms on 35 stars — per-pixel work is back" % dt)
	else:
		print("[fow]   fog update on 35 stars: %d ms (was 5300 ms per pixel)" % dt)
	game.free()

	var ok := _fails.is_empty()
	print("[fow] RESULT %s — span fill matches the per-pixel picture exactly, and stays fast%s" % [
		"PASS" if ok else "FAIL", "" if ok else " (%d check(s) failed)" % _fails.size()])
	quit(0 if ok else 1)


func _fail(msg: String) -> void:
	_fails.append(msg)
	print("[fow]   FAIL ", msg)
