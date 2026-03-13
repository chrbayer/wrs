class_name TouchHandler
extends Node

## Centralised touch gesture state machine for FUT-23.
## Emits high-level signals (tap, double_tap, long_press, drag_*)
## so main.gd can respond without caring about raw InputEventScreenTouch/Drag.
##
## Usage: instantiate as a child of Main, call process_event() from
## _unhandled_input when _touch_mode is true.

# ── Tunables ────────────────────────────────────────────────────────────────
const LONG_PRESS_MS:      int   = 500   # Hold duration for long-press
const TAP_MAX_MS:         int   = 300   # Max finger-up delay for a tap
const TAP_MAX_MOVE_PX:    float = 10.0  # Max drift before tap is cancelled
const DOUBLE_TAP_MS:      int   = 350   # Max gap between two taps
const DOUBLE_TAP_DIST_PX: float = 40.0  # Max position spread for double-tap

# ── Signals ─────────────────────────────────────────────────────────────────
signal tap(screen_pos: Vector2)
signal double_tap(screen_pos: Vector2)
signal long_press(screen_pos: Vector2)
signal drag_begin(screen_pos: Vector2)
signal drag_delta(delta: Vector2)
signal drag_end()

# ── State ────────────────────────────────────────────────────────────────────
enum _State { IDLE, ONE_DOWN, DRAGGING }

var _state: _State = _State.IDLE

## Finger-down data for the tracked (first) touch point
var _touch_index: int       = -1
var _touch_start_pos:  Vector2 = Vector2.ZERO
var _touch_start_time: int     = 0
var _touch_last_pos:   Vector2 = Vector2.ZERO

## Previous tap data for double-tap detection
var _last_tap_pos:  Vector2 = Vector2.ZERO
var _last_tap_time: int     = 0

var _long_press_timer: Timer


func _ready() -> void:
	_long_press_timer = Timer.new()
	_long_press_timer.one_shot = true
	_long_press_timer.wait_time = LONG_PRESS_MS / 1000.0
	_long_press_timer.timeout.connect(_on_long_press_timeout)
	add_child(_long_press_timer)


## Entry point — called by main.gd for every InputEventScreenTouch/Drag
## when _touch_mode is active.
func process_event(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		_handle_touch(event)
	elif event is InputEventScreenDrag:
		_handle_drag(event)


# ── Internal handlers ────────────────────────────────────────────────────────

func _handle_touch(event: InputEventScreenTouch) -> void:
	if event.pressed:
		# Only track the first finger for tap/long-press/drag
		if _state == _State.IDLE:
			_touch_index     = event.index
			_touch_start_pos  = event.position
			_touch_last_pos   = event.position
			_touch_start_time = Time.get_ticks_msec()
			_state = _State.ONE_DOWN
			_long_press_timer.start()
	else:
		# Finger released — only process if it is our tracked finger
		if event.index != _touch_index:
			return
		_long_press_timer.stop()

		match _state:
			_State.ONE_DOWN:
				var elapsed: int   = Time.get_ticks_msec() - _touch_start_time
				var moved:   float = event.position.distance_to(_touch_start_pos)
				if elapsed <= TAP_MAX_MS and moved <= TAP_MAX_MOVE_PX:
					_emit_tap(_touch_start_pos)
				_reset()
			_State.DRAGGING:
				emit_signal("drag_end")
				_reset()


func _handle_drag(event: InputEventScreenDrag) -> void:
	if event.index != _touch_index:
		return
	match _state:
		_State.ONE_DOWN:
			var moved: float = event.position.distance_to(_touch_start_pos)
			if moved > TAP_MAX_MOVE_PX:
				# Movement threshold crossed — become a drag
				_long_press_timer.stop()
				_state = _State.DRAGGING
				emit_signal("drag_begin", _touch_start_pos)
				emit_signal("drag_delta", event.relative)
		_State.DRAGGING:
			emit_signal("drag_delta", event.relative)
	_touch_last_pos = event.position


func _on_long_press_timeout() -> void:
	if _state == _State.ONE_DOWN:
		_state = _State.IDLE   # consume — no tap will fire
		_touch_index = -1
		emit_signal("long_press", _touch_start_pos)


func _emit_tap(pos: Vector2) -> void:
	var now: int = Time.get_ticks_msec()
	var since_last: int   = now - _last_tap_time
	var dist_last:  float = pos.distance_to(_last_tap_pos)

	if since_last <= DOUBLE_TAP_MS and dist_last <= DOUBLE_TAP_DIST_PX:
		# Double-tap confirmed — clear last-tap so a third tap starts fresh
		_last_tap_time = 0
		emit_signal("double_tap", pos)
	else:
		_last_tap_pos  = pos
		_last_tap_time = now
		emit_signal("tap", pos)


func _reset() -> void:
	_state = _State.IDLE
	_touch_index = -1
