class_name DrawScale
extends RefCounted

## Line and dot sizes in DEVICE pixels (SC-25b).
##
## Everything this game draws goes through at least one scaling step, and often two:
##
##   1. `stretch/mode = canvas_items` against a 1920×1080 design viewport — any smaller window
##      scales the whole canvas down (0.667 at 1280×720).
##   2. the map overlays live under `MapContainer`, which carries `_map_zoom` on top of that.
##
## A line whose width is given in canvas units therefore has no fixed size on screen. Below one
## device pixel it stops being reliably rasterised at all: whether it appears depends on where it
## falls in the pixel grid, which is FIXED for a given position — so it does not flicker, it is
## simply always missing there. That is how it was found: single rounds in the statistics chart had
## no crosshair however often they were clicked, while their neighbours drew fine.
##
## The rule here is "at least N real pixels, and never thinner than the design width": zooming or
## shrinking may not make a line disappear, and enlarging may not make it hairline-thin either.
##
## `get_global_transform_with_canvas()` is what makes this work for both scaling steps — it is the
## full item-space → device transform, so a Node2D under a zoomed MapContainer gets the zoom folded
## in without anyone having to remember that it is there.

## Lines that carry meaning on their own (paths, arrows, crosshairs, outlines of markers).
const MIN_LINE_PX := 2.0
## Frames, reference lines, decorative rims — one real pixel is enough, but it must be one.
const MIN_HAIRLINE_PX := 1.0
## Filled dots: the DIAMETER has to survive, so a dot never collapses to nothing when zoomed out.
const MIN_DOT_PX := 3.0


## Item-space → device scale, including the canvas stretch and every parent's scale (map zoom).
static func scale_of(item: CanvasItem) -> float:
	if item == null:
		return 1.0
	return item.get_global_transform_with_canvas().get_scale().x


## Width to pass to draw_line/draw_arc/draw_polyline so it covers at least `min_device_px` real
## pixels, while never going below the design width.
static func w(item: CanvasItem, design_w: float, min_device_px: float = MIN_LINE_PX) -> float:
	return w_for_scale(design_w, min_device_px, scale_of(item))


## Hairline variant — frames and reference lines, where 2 px would look heavy.
static func hair(item: CanvasItem, design_w: float = 1.0) -> float:
	return w_for_scale(design_w, MIN_HAIRLINE_PX, scale_of(item))


## The arithmetic on its own, so the rule is checkable without a rendering device.
static func w_for_scale(design_w: float, min_device_px: float, scale: float) -> float:
	if scale <= 0.0:
		return design_w        # degenerate transform: fall back rather than divide by it
	return maxf(design_w, min_device_px / scale)


## Radius for a small FILLED dot. Only for decorative dots — never for a radius that means something
## in the game (a sensor range, an intercept radius): those must keep their value, and it is their
## outline width that needs the treatment instead.
static func r(item: CanvasItem, design_r: float, min_device_px: float = MIN_DOT_PX) -> float:
	return w_for_scale(design_r, min_device_px * 0.5, scale_of(item))


## Snap a coordinate to the device pixel grid, so a thin line sits ON a pixel instead of straddling
## two and being drawn at half intensity in each.
static func snap(item: CanvasItem, v: float) -> float:
	var s := scale_of(item)
	if s <= 0.0:
		return v
	return round(v * s) / s
