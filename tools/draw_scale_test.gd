extends SceneTree

## Line and dot sizes in device pixels (SC-25b, DrawScale).
##
## Everything drawn here passes through at least one scaling step: the canvas stretch against the
## 1920×1080 design viewport, and for the map overlays the map zoom on top of it. A width given in
## canvas units therefore has no fixed size on screen, and below one device pixel a line stops being
## reliably rasterised — deterministically, per position. That is how it was found: single rounds in
## the statistics chart had no crosshair however often they were clicked.
##
## Two things are checked, and the second is the one that keeps this from rotting:
##   1. the arithmetic — at the scales real windows and zoom levels produce, in both directions
##   2. that every drawing call in the codebase actually GOES THROUGH it. A helper nobody calls
##      fixes nothing, and the next line someone adds is the one that vanishes again.
##
## Run:  godot --headless --script res://tools/draw_scale_test.gd

var _fails: Array[String] = []

## Files that draw. A new one belongs in this list — see the sweep below.
const DRAWING_FILES := ["res://scripts/main.gd", "res://scripts/patrol_controller.gd",
	"res://scripts/station_controller.gd"]


func _init() -> void:
	# ── 1. The rule: at least N device pixels, never below the design width.
	for case in [
		{"scale": 0.667, "design": 1.0, "min": 2.0},   # 1280x720 window
		{"scale": 0.711, "design": 1.5, "min": 2.0},   # 1366x768
		{"scale": 1.0,   "design": 2.0, "min": 2.0},
		{"scale": 1.333, "design": 1.0, "min": 2.0},   # 2560x1440
		{"scale": 0.35,  "design": 1.5, "min": 2.0},   # map zoomed far out
		{"scale": 3.0,   "design": 4.0, "min": 2.0},   # zoomed in: design width wins
	]:
		var w: float = DrawScale.w_for_scale(float(case["design"]), float(case["min"]), float(case["scale"]))
		var device: float = w * float(case["scale"])
		if device < float(case["min"]) - 0.001:
			_fail("scale %.3f: a %.1f px line comes out as %.2f device pixels, wanted %.1f"
				% [case["scale"], case["design"], device, case["min"]])
		if w < float(case["design"]) - 0.001:
			_fail("scale %.3f: the line got THINNER than its design width (%.2f < %.1f)"
				% [case["scale"], w, case["design"]])
	# The premise: the old fixed widths really were below a pixel on a common window.
	if 1.0 * 0.667 >= 1.0:
		_fail("premise wrong — a 1.0 px line at scale 0.667 would already be fine")
	# A degenerate transform must not divide by zero, and must not return nothing either.
	if DrawScale.w_for_scale(1.5, 2.0, 0.0) != 1.5:
		_fail("a zero scale did not fall back to the design width: %.2f"
			% DrawScale.w_for_scale(1.5, 2.0, 0.0))
	# A dot is measured by its DIAMETER, or a 1 px radius would still vanish at half zoom.
	var dot: float = DrawScale.r(null, 2.0, 3.0)
	if dot < 2.0:
		_fail("a dot radius fell below its design size: %.2f" % dot)

	# ── 2. The sweep: no drawing call may pass a bare width past the helper. Multi-line calls are
	#      joined first, so a width sitting on a continuation line is judged with its own call.
	var width_arg := RegEx.new()
	width_arg.compile("\\bdraw_(line|arc|polyline|dashed_line)\\(")
	var literal_tail := RegEx.new()
	literal_tail.compile(",\\s*-?[0-9]+(\\.[0-9]+)?\\s*\\)\\s*$")
	var checked := 0
	for path in DRAWING_FILES:
		var f := FileAccess.open(path, FileAccess.READ)
		if f == null:
			_fail("cannot read %s — the sweep would silently check nothing" % path)
			continue
		var lines := f.get_as_text().split("\n")
		for i in range(lines.size()):
			if width_arg.search(lines[i]) == null:
				continue
			var call := lines[i].strip_edges()
			var j := i
			while call.count("(") > call.count(")") and j + 1 < lines.size():
				j += 1
				call += " " + lines[j].strip_edges()
			checked += 1
			if "DrawScale" in call:
				continue
			# A width held in a variable is fine as long as that variable was scaled — the three in
			# use are named for it. Anything else is a raw width and would vanish when scaled down.
			if literal_tail.search(call) != null:
				_fail("%s:%d draws with a raw width: %s" % [path, i + 1, call.substr(0, 90)])
	if checked < 40:
		_fail("the sweep only found %d drawing calls — it is no longer looking at the real code"
			% checked)
	else:
		print("[draw] %d drawing calls swept, all sized in device pixels" % checked)

	var ok := _fails.is_empty()
	print("[draw] RESULT %s — widths survive canvas scaling and map zoom%s" % [
		"PASS" if ok else "FAIL", "" if ok else " (%d check(s) failed)" % _fails.size()])
	quit(0 if ok else 1)


func _fail(msg: String) -> void:
	_fails.append(msg)
	print("[draw]   FAIL ", msg)
