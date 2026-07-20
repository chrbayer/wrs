extends Node2D
class_name StarSystem

## Represents a star system that can be owned by players

signal system_clicked(system: StarSystem)
signal system_double_clicked(system: StarSystem)
signal system_right_clicked(system: StarSystem)
signal system_hover_started(system: StarSystem)
signal system_hover_ended(system: StarSystem)

enum ProductionMode {
	FIGHTERS,
	BOMBERS,
	UPGRADE,
	BATTERY_BUILD,
	SHIELD_ACTIVATE
}

@export var system_id: int = 0
@export var system_name: String = "System"
@export var owner_id: int = -1  # -1 = neutral
@export var fighter_count: int = 10
@export var bomber_count: int = 0
@export var production_rate: int = 2  # Fighters produced per turn
@export var battery_count: int = 0  # Defense batteries (max 5)
@export var carrier_count: int = 0  # FUT-38: parked carriers (capital transports) in this garrison

var production_mode: ProductionMode = ProductionMode.FIGHTERS
var bomber_production_progress: float = 0.0  # Batch delivery every 2 turns
var is_rebel: bool = false          # True after rebels seize this system

# Combat-report suspense (C-24, display-only): while set, the star RENDERS these values instead of its real
# owner/garrison, so a system's outcome stays hidden until the player reaches its report. Does not touch
# game state — only _get_owner_color / _update_labels read it. Cleared via clear_display_snapshot().
var _disp_override: bool = false
var _disp_owner: int = -1
var _disp_fighters: int = 0
var _disp_bombers: int = 0
var _disp_rebel: bool = false
var rebel_production_decay: int = 0  # Cumulative rate reduction while rebel
var rebellion_protected_until_turn: int = -1  # Immune to rebellion until this turn (after a suppressed/reconquered revolt)
var upgrade_progress: float = 0.0  # Progress towards next production rate
var battery_build_progress: float = 0.0  # Progress towards next battery (2 turns per battery)
var shield_activate_progress: int = 0
var shield_activate_partner_id: int = -1

var is_selected: bool = false
var is_hovered: bool = false
var is_remembered: bool = false  # Fog of war: seen before but not currently visible

# Selection animation
var selection_pulse_time: float = 0.0
const PULSE_SPEED: float = 2.0  # Cycles per second
const HALO_SIZE: float = 12.0  # Extra pixels for halo effect
const SELECTION_OUTLINE_WIDTH: float = 4.0

@onready var collision_shape: CollisionShape2D = $Area2D/CollisionShape2D
@onready var label: Label = $Label
@onready var name_label: Label = $NameLabel


func _get_radius() -> float:
	# Radius based on production rate (1-8) -> (12.5-30 px)
	return 10.0 + (production_rate * 2.5)

var sprite: Sprite2D = null
# Selection ring + halo as a SEPARATE sprite, generated once. The pulse animates its modulate.a
# (cheap GPU op) instead of regenerating the whole star texture pixel-by-pixel every frame.
var _sel_sprite: Sprite2D = null
var _sel_sprite_radius: float = -1.0  # radius the current _sel_sprite texture was built for


func _ready() -> void:
	# Create circle using Sprite2D with generated texture
	_create_sprite_visual()

	update_visuals()

	# Setup collision shape based on production rate
	var shape = CircleShape2D.new()
	shape.radius = _get_radius() + 10
	collision_shape.shape = shape

	# Only the currently selected star needs per-frame processing (the pulse). set_selected() toggles it.
	set_process(false)


## Runs only while this star is selected (see set_selected). Animates the selection pulse cheaply
## by fading the pre-built selection sprite's alpha — no per-frame texture regeneration.
func _process(delta: float) -> void:
	if not is_selected:
		return
	selection_pulse_time += delta * PULSE_SPEED
	if _sel_sprite:
		var pulse: float = (sin(selection_pulse_time * TAU) + 1.0) / 2.0
		_sel_sprite.modulate.a = 0.8 + pulse * 0.2


func _create_sprite_visual() -> void:
	# Create a circle texture programmatically (with extra space for halo)
	var radius = _get_radius()
	var total_size = int((radius + HALO_SIZE + SELECTION_OUTLINE_WIDTH) * 2 + 4)
	var img = Image.create(total_size, total_size, false, Image.FORMAT_RGBA8)
	var center = Vector2(total_size / 2.0, total_size / 2.0)
	var color = _get_owner_color()

	# Fill with circle (no selection initially)
	for x in range(img.get_width()):
		for y in range(img.get_height()):
			var dist = Vector2(x, y).distance_to(center)
			if dist <= radius:
				img.set_pixel(x, y, color)
			elif dist <= radius + 2:
				img.set_pixel(x, y, color.lightened(0.3))
			else:
				img.set_pixel(x, y, Color(0, 0, 0, 0))

	var texture = ImageTexture.create_from_image(img)
	sprite = Sprite2D.new()
	sprite.texture = texture
	add_child(sprite)


func _get_owner_color() -> Color:
	# Display-override (combat-report suspense) renders the snapshot owner instead of the real one.
	var o_id: int = _disp_owner if _disp_override else owner_id
	var o_rebel: bool = _disp_rebel if _disp_override else is_rebel
	var color: Color
	if o_id == ShipTypes.MARAUDER_OWNER_ID:
		color = Player.MARAUDER_COLOR
	elif o_id < 0:
		color = Player.get_rebel_color() if o_rebel else Player.get_neutral_color()
	else:
		color = Player.get_player_color(o_id)
	# Desaturate and darken for remembered (fog of war) systems
	if is_remembered:
		color = color.darkened(0.5)
		color.s *= 0.3  # Reduce saturation
	return color


func update_visuals() -> void:
	_update_circle_visuals()
	_update_labels()


func _update_circle_visuals() -> void:
	if sprite:
		# Regenerate the BASE texture (core + outline) with the current owner colour. The animated
		# selection ring/halo lives on a separate sprite (_sel_sprite) so this only runs on real state
		# changes, never per frame.
		var radius = _get_radius()
		var total_size = int((radius + HALO_SIZE + SELECTION_OUTLINE_WIDTH) * 2 + 4)
		var img = Image.create(total_size, total_size, false, Image.FORMAT_RGBA8)
		var center = Vector2(total_size / 2.0, total_size / 2.0)
		var color = _get_owner_color()

		for x in range(img.get_width()):
			for y in range(img.get_height()):
				var dist = Vector2(x, y).distance_to(center)
				if dist <= radius:
					img.set_pixel(x, y, color)  # star core
				elif dist <= radius + 2:
					img.set_pixel(x, y, color.lightened(0.3))  # normal outline
				else:
					img.set_pixel(x, y, Color(0, 0, 0, 0))

		sprite.texture = ImageTexture.create_from_image(img)

	_update_selection_sprite()


## Build the selection ring + halo texture once (at reference alpha), on a separate sprite whose
## modulate.a is pulsed by _process. Rebuilt only if the star radius changed (production rate).
func _ensure_selection_sprite() -> void:
	var radius = _get_radius()
	if _sel_sprite != null and _sel_sprite_radius == radius:
		return
	if _sel_sprite != null:
		_sel_sprite.visible = false
		_sel_sprite.queue_free()
	var total_size = int((radius + HALO_SIZE + SELECTION_OUTLINE_WIDTH) * 2 + 4)
	var img = Image.create(total_size, total_size, false, Image.FORMAT_RGBA8)
	var center = Vector2(total_size / 2.0, total_size / 2.0)
	for x in range(img.get_width()):
		for y in range(img.get_height()):
			var dist = Vector2(x, y).distance_to(center)
			if dist <= radius + 2:
				img.set_pixel(x, y, Color(0, 0, 0, 0))  # core area is the base sprite's job
			elif dist <= radius + 2 + SELECTION_OUTLINE_WIDTH:
				img.set_pixel(x, y, Color(0.0, 0.9, 1.0, 1.0))  # solid ring (alpha pulsed via modulate)
			elif dist <= radius + 2 + SELECTION_OUTLINE_WIDTH + HALO_SIZE:
				var halo_dist = dist - (radius + 2 + SELECTION_OUTLINE_WIDTH)
				img.set_pixel(x, y, Color(0.0, 0.9, 1.0, (1.0 - halo_dist / HALO_SIZE) * 0.5))  # halo
			else:
				img.set_pixel(x, y, Color(0, 0, 0, 0))
	_sel_sprite = Sprite2D.new()
	_sel_sprite.texture = ImageTexture.create_from_image(img)
	_sel_sprite.visible = false
	_sel_sprite.z_index = -1  # behind the base star sprite + labels (matches the old baked-in look)
	_sel_sprite_radius = radius
	add_child(_sel_sprite)


## Keep the selection overlay in sync with is_selected (visibility only; alpha is animated in _process).
func _update_selection_sprite() -> void:
	if is_selected:
		_ensure_selection_sprite()
		_sel_sprite.modulate.a = 1.0
		_sel_sprite.visible = true
	elif _sel_sprite != null:
		_sel_sprite.visible = false


func _update_labels() -> void:
	var radius = _get_radius()
	if label:
		# Show fighters/bombers count (snapshot values while a display-override is active)
		var l_f: int = _disp_fighters if _disp_override else fighter_count
		var l_b: int = _disp_bombers if _disp_override else bomber_count
		if l_b > 0:
			label.text = "%d/%d" % [l_f, l_b]
		else:
			label.text = str(l_f)

		# Add battery indicator if batteries exist
		if battery_count > 0:
			label.text += " [%d]" % battery_count

		# FUT-38: carriers parked in this garrison
		if carrier_count > 0:
			label.text += " C%d" % carrier_count

		label.add_theme_color_override("font_color", Color.WHITE)
		# Position label above the star based on radius
		label.position = Vector2(-40, -radius - 30)
	if name_label:
		name_label.text = system_name
		name_label.add_theme_color_override("font_color", Color.WHITE)
		# Position name label below the star based on radius
		name_label.position = Vector2(-60, radius + 5)


## Combat-report suspense: render this pre/stage snapshot (owner + garrison) instead of the real state,
## so the star does not reveal its outcome until the player reaches its report. Display-only.
func apply_display_snapshot(o_owner: int, o_fighters: int, o_bombers: int, o_rebel: bool) -> void:
	_disp_override = true
	_disp_owner = o_owner
	_disp_fighters = o_fighters
	_disp_bombers = o_bombers
	_disp_rebel = o_rebel
	update_visuals()


## Drop the display-override and re-render the real owner/garrison.
func clear_display_snapshot() -> void:
	if not _disp_override:
		return
	_disp_override = false
	update_visuals()


## Hide the entire star system (fog of war - not in visibility range)
func hide_system() -> void:
	visible = false
	is_remembered = false


## Show the star system
func show_system() -> void:
	visible = true
	is_remembered = false


## Show hidden info for fog of war (visible but not owned)
func show_hidden_info(memory: Dictionary = {}) -> void:
	is_remembered = false
	if label:
		var text = _format_intel(memory, false)
		label.text = text


## Show remembered info (fog of war - previously seen but not currently visible)
func show_remembered_info(memory: Dictionary) -> void:
	visible = true
	is_remembered = true
	if label:
		label.text = _format_intel(memory, true)
		label.add_theme_color_override("font_color", Color(0.5, 0.5, 0.5))
	if name_label:
		name_label.add_theme_color_override("font_color", Color(0.5, 0.5, 0.5))
	_update_circle_visuals()


## Format ship/battery intel from memory for display
func _format_intel(memory: Dictionary, is_memory: bool) -> String:
	var known_fighters = memory.get("fighter_count", "?")
	var known_bombers = memory.get("bomber_count", 0)
	var known_batteries = memory.get("battery_count", -1)
	var has_batteries_flag = memory.get("has_batteries", battery_count > 0)

	var text = ""
	if known_fighters is int or known_fighters is float:
		# Known counts from combat intel — show in parentheses.
		# JSON parsing turns all numbers to float, so accept both.
		if known_bombers > 0:
			text = "(%d/%d)" % [int(known_fighters), int(known_bombers)]
		else:
			text = "(%d)" % int(known_fighters)
	else:
		text = "?"

	# Battery display
	if known_batteries > 0:
		text += " [(%d)]" % known_batteries
	elif has_batteries_flag:
		text += " [?]"

	return text


## Show actual fighter/bomber count
func show_fighter_count() -> void:
	_update_labels()


func set_selected(selected: bool) -> void:
	is_selected = selected
	if not selected:
		selection_pulse_time = 0.0
	# Only the selected star runs _process (the pulse). Toggling this lets the engine idle (low-processor
	# mode) when nothing is selected — no per-frame texture regeneration.
	set_process(selected)
	_update_selection_sprite()


func set_system_owner(new_owner: int) -> void:
	owner_id = new_owner
	update_visuals()


func add_fighters(count: int) -> void:
	fighter_count = max(0, fighter_count + count)
	update_visuals()


func add_bombers(count: int) -> void:
	bomber_count = max(0, bomber_count + count)
	update_visuals()


func remove_fighters(count: int) -> int:
	var removed = min(fighter_count, count)
	fighter_count -= removed
	update_visuals()
	return removed


func remove_bombers(count: int) -> int:
	var removed = min(bomber_count, count)
	bomber_count -= removed
	update_visuals()
	return removed


func get_total_ships() -> int:
	return fighter_count + bomber_count


## Process production for this turn based on production mode
func process_production(ring_bonus: float = 0.0) -> void:
	if owner_id < 0:
		# Rebel systems produce fighters with a decaying rate (floor: MIN_PRODUCTION_RATE)
		if is_rebel:
			var effective_rebel_rate: int = max(ShipTypes.MIN_PRODUCTION_RATE, production_rate - rebel_production_decay)
			fighter_count += effective_rebel_rate
			rebel_production_decay += ShipTypes.REBELLION_PRODUCTION_DECAY
			update_visuals()
		return

	var effective_rate: int = production_rate
	if ring_bonus > 0.0:
		effective_rate = int(production_rate * (1.0 + ring_bonus))
		effective_rate = max(effective_rate, production_rate)  # At least base rate

	match production_mode:
		ProductionMode.FIGHTERS:
			fighter_count += effective_rate
		ProductionMode.BOMBERS:
			# Half production rate (FUT-07): full batch every 2 turns
			bomber_production_progress += ShipTypes.BOMBER_PRODUCTION_MULTIPLIER
			if bomber_production_progress >= 1.0:
				bomber_count += effective_rate
				bomber_production_progress = 0.0
		ProductionMode.UPGRADE:
			if production_rate < ShipTypes.MAX_PRODUCTION_RATE:
				upgrade_progress += 1.0 / production_rate
				if upgrade_progress >= 1.0:
					production_rate += 1
					upgrade_progress = 0.0
					# Keep upgrading until at least level 3
					if production_rate >= 3:
						production_mode = ProductionMode.FIGHTERS
		ProductionMode.BATTERY_BUILD:
			if battery_count < ShipTypes.MAX_BATTERIES:
				# PR-08d: build effort scales with the system's output (like fighters/bombers), not
				# with wall-clock turns. Build time still rises with the target level; the reference
				# rate keeps a rate-3 world on the old schedule (battery k in k+1 turns).
				battery_build_progress += float(effective_rate) \
						/ (ShipTypes.BATTERY_BUILD_REFERENCE_RATE * (battery_count + 1))
				if battery_build_progress >= 1.0:
					battery_count += 1
					battery_build_progress = 0.0
					# Keep building until at least 2 batteries
					if battery_count >= 2:
						production_mode = ProductionMode.FIGHTERS
		ProductionMode.SHIELD_ACTIVATE:
			pass  # No production during shield activation

	update_visuals()


## Apply production damage from bomber attack
## damage_ratio is the ratio of attackers to defenders (capped at reasonable values)
func apply_production_damage(damage_ratio: float) -> int:
	var damage = int(ceil(damage_ratio))
	var old_rate = production_rate
	production_rate = max(ShipTypes.MIN_PRODUCTION_RATE, production_rate - damage)
	update_visuals()
	return old_rate - production_rate


## Apply conquest penalty (FUT-08)
func apply_conquest_penalty() -> void:
	production_rate = max(ShipTypes.MIN_PRODUCTION_RATE, production_rate - ShipTypes.CONQUEST_PRODUCTION_LOSS)
	update_visuals()


## Apply extra rate penalty when a rebel system is reconquered and reset rebel state
func apply_rebel_reconquest_penalty() -> void:
	production_rate = max(ShipTypes.MIN_PRODUCTION_RATE, production_rate - 1)
	is_rebel = false
	rebel_production_decay = 0
	update_visuals()


## Set production mode
func set_production_mode(mode: ProductionMode) -> void:
	production_mode = mode
	# Reset progress when switching modes
	if mode != ProductionMode.BOMBERS:
		bomber_production_progress = 0.0
	if mode != ProductionMode.UPGRADE:
		upgrade_progress = 0.0
	if mode != ProductionMode.BATTERY_BUILD:
		battery_build_progress = 0.0
	if mode != ProductionMode.SHIELD_ACTIVATE:
		shield_activate_progress = 0
		shield_activate_partner_id = -1


## Get current production mode as string
func get_production_mode_string() -> String:
	match production_mode:
		ProductionMode.FIGHTERS:
			return UiStrings.t("prod_fighters_status") % production_rate
		ProductionMode.BOMBERS:
			var total_turns = int(1.0 / ShipTypes.BOMBER_PRODUCTION_MULTIPLIER)
			var done_turns = int(bomber_production_progress * total_turns)
			return UiStrings.t("prod_bombers_status") % [done_turns, total_turns]
		ProductionMode.UPGRADE:
			var total_turns = production_rate
			var done_turns = int(upgrade_progress * total_turns)
			return UiStrings.t("prod_upgrade_status") % [done_turns, total_turns]
		ProductionMode.BATTERY_BUILD:
			# PR-08d: turns now depend on the production rate, so derive them from the per-turn step
			# instead of assuming the old fixed (battery_count + 1) schedule.
			var per_turn: float = float(production_rate) \
					/ (ShipTypes.BATTERY_BUILD_REFERENCE_RATE * (battery_count + 1))
			var total_turns = int(ceil(1.0 / max(per_turn, 0.0001)))
			var done_turns = int(battery_build_progress * total_turns)
			return UiStrings.t("prod_battery_status") % [done_turns, total_turns]
		ProductionMode.SHIELD_ACTIVATE:
			return UiStrings.t("prod_shield_status") % [shield_activate_progress, ShipTypes.SHIELD_ACTIVATE_TIME]
	return "Unknown"



## Serialize all game-logic state to a Dictionary (for network/save)
func to_dict() -> Dictionary:
	return {
		"system_id": system_id,
		"system_name": system_name,
		"owner_id": owner_id,
		"fighter_count": fighter_count,
		"bomber_count": bomber_count,
		"production_rate": production_rate,
		"battery_count": battery_count,
		"carrier_count": carrier_count,
		"production_mode": int(production_mode),
		"bomber_production_progress": bomber_production_progress,
		"upgrade_progress": upgrade_progress,
		"battery_build_progress": battery_build_progress,
		"shield_activate_progress": shield_activate_progress,
		"shield_activate_partner_id": shield_activate_partner_id,
		"is_rebel": is_rebel,
		"rebel_production_decay": rebel_production_decay,
		"rebellion_protected_until_turn": rebellion_protected_until_turn,
		"position_x": position.x,
		"position_y": position.y,
	}


## Apply game-logic state from a Dictionary (inverse of to_dict)
func apply_dict(d: Dictionary) -> void:
	owner_id = d["owner_id"]
	# fighter_count may be "?" (FoW placeholder) for non-owned systems — treat as 0
	var fc = d["fighter_count"]
	fighter_count = int(fc) if (fc is int or fc is float) else 0
	bomber_count = d["bomber_count"]
	production_rate = d["production_rate"]
	battery_count = d["battery_count"]
	carrier_count = d.get("carrier_count", 0)  # FUT-38 (additive; old saves lack it)
	production_mode = d["production_mode"] as ProductionMode
	bomber_production_progress = d["bomber_production_progress"]
	upgrade_progress = d["upgrade_progress"]
	battery_build_progress = d["battery_build_progress"]
	shield_activate_progress = d["shield_activate_progress"]
	shield_activate_partner_id = d["shield_activate_partner_id"]
	is_rebel = d["is_rebel"]
	rebel_production_decay = d["rebel_production_decay"]
	rebellion_protected_until_turn = d.get("rebellion_protected_until_turn", -1)  # additive; old saves lack it
	update_visuals()


func get_distance_to(other_system: StarSystem) -> float:
	return position.distance_to(other_system.position)


func _on_area_2d_input_event(_viewport: Node, event: InputEvent, _shape_idx: int) -> void:
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
			if event.double_click:
				system_double_clicked.emit(self)
			else:
				system_clicked.emit(self)
		elif event.button_index == MOUSE_BUTTON_RIGHT and event.pressed:
			# UI-01a: right-click dispatches ships from the selected source (desktop);
			# left-click only ever selects a star now. Single signal on every right press —
			# main.gd does its own timing-based double-click detection (UI-01b), which is
			# reliable regardless of physics-picking quirks / input consumption.
			system_right_clicked.emit(self)


func _on_area_2d_mouse_entered() -> void:
	is_hovered = true
	queue_redraw()
	system_hover_started.emit(self)


func _on_area_2d_mouse_exited() -> void:
	is_hovered = false
	queue_redraw()
	system_hover_ended.emit(self)
