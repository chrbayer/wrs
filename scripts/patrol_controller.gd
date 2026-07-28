class_name PatrolController

## Static controller for patrol and intercept functions.
## All functions take `main: Node` as the first parameter to access game state.
## Extracted from main.gd to keep it lean.

const PATROL_WP_RADIUS := 12.0   # Waypoint marker click/draw radius
const PATROL_SHIP_SIZE := 9.0    # Fleet position triangle size


## Returns all patrol fleets (in transit) whose home system is `system_id`.
## A patrol's home is: source_system_id when outbound, target_system_id when inbound.
static func get_patrols_from_system(main: Node, system_id: int) -> Array:
	var result: Array = []
	for fleet: Fleet in main.fleets_in_transit:
		if not fleet.is_patrol or fleet.owner_id != main.current_player:
			continue
		var home_id: int = fleet.source_system_id if fleet.outbound else fleet.target_system_id
		if home_id == system_id:
			result.append(fleet)
	return result


## Returns the patrol fleet (owned by current_player) whose waypoint marker
## contains `pos`, or null if none.
static func get_patrol_at_waypoint(main: Node, pos: Vector2) -> Fleet:
	for fleet: Fleet in main.fleets_in_transit:
		if not fleet.is_patrol or fleet.owner_id != main.current_player:
			continue
		if pos.distance_to(fleet.waypoint) <= PATROL_WP_RADIUS + 4.0:
			return fleet
	return null


## Show patrol fleet info in status bar for the currently selected patrol.
static func show_patrol_selection_info(main: Node) -> void:
	if main.selected_patrol_fleet == null:
		return
	var fleet: Fleet = main.selected_patrol_fleet
	var leg: String = main._t("patrol_outbound") if fleet.outbound else main._t("patrol_inbound")
	var ships: String = main._t("patrol_ships_fighters") % fleet.fighter_count
	if fleet.bomber_count > 0:
		ships += main._t("patrol_ships_bombers_sfx") % fleet.bomber_count
	var turns: int = fleet.get_turns_remaining(main.current_turn)
	var mode: String = main._t("patrol_mode_continuous") if fleet.cyclic else main._t("patrol_mode_finishing")
	var hint: String = main._t("patrol_cyclic_hint") if fleet.cyclic else ""
	var home_pos_s: Vector2 = main._get_entity_position(fleet.source_system_id if fleet.outbound else fleet.target_system_id)
	var turns_home_s: int = turns
	if fleet.outbound and home_pos_s != Vector2.ZERO:
		var dist_wp_home_s: float = fleet.waypoint.distance_to(home_pos_s)
		turns_home_s += Fleet.calculate_travel_time(dist_wp_home_s, fleet.fighter_count, fleet.bomber_count)
	main.system_info_label.text = main._t("patrol_selection_status") % [ships, leg, turns, mode, turns_home_s, hint]


## Called when the "Patrol" button in the action panel is pressed.
## Enters patrol placement mode: player clicks a waypoint on the map.
static func on_patrol_pressed(main: Node) -> void:
	if not main.selected_system or main.selected_system.owner_id != main.current_player:
		return
	main.patrol_source_system = main.selected_system
	main.patrol_mode = true
	main.action_panel.visible = false
	main.patrol_waypoint_preview = main.patrol_source_system.position
	main.system_info_label.text = main._t("patrol_hint_start")
	main.queue_redraw()


## Called when the "Order Return" button in the action panel is pressed.
## Sets cyclic=false on all patrols from the selected system so they fly home and land.
static func on_cancel_patrol_pressed(main: Node) -> void:
	if not main.selected_system:
		return
	var patrols = get_patrols_from_system(main, main.selected_system.system_id)
	for fleet in patrols:
		fleet.cyclic = false
	# Refresh action panel to reflect new state
	main._show_action_panel(main.selected_system)


## Opens the patrol configuration panel at the given world-space waypoint.
static func open_patrol_panel(main: Node, waypoint: Vector2) -> void:
	if not main.patrol_source_system:
		return
	var sys: StarSystem = main.patrol_source_system
	# Show/hide fighter row
	var has_fighters: bool = sys.fighter_count > 0
	main.patrol_fighter_label.visible = has_fighters
	main.patrol_fighter_slider.visible = has_fighters
	if has_fighters:
		main.patrol_fighter_slider.max_value = sys.fighter_count
		main.patrol_fighter_slider.value = sys.fighter_count
	else:
		main.patrol_fighter_slider.max_value = 0
		main.patrol_fighter_slider.value = 0
	# Show/hide bomber row
	var has_bombers: bool = sys.bomber_count > 0
	main.patrol_bomber_label.visible = has_bombers
	main.patrol_bomber_slider.visible = has_bombers
	main.patrol_bomber_info_label.visible = has_bombers
	if has_bombers:
		main.patrol_bomber_slider.max_value = sys.bomber_count
		main.patrol_bomber_slider.value = 0
	else:
		main.patrol_bomber_slider.max_value = 0
		main.patrol_bomber_slider.value = 0
	main.patrol_cyclic_check.button_pressed = true
	update_patrol_count_label(main)

	# Position panel outside the maximum possible sensor radius
	var vp_size: Vector2 = main.get_viewport().get_visible_rect().size
	var panel_size: Vector2 = main.patrol_panel.size
	if panel_size == Vector2.ZERO:
		panel_size = main.patrol_panel.custom_minimum_size
	var max_total: int = mini(sys.fighter_count + sys.bomber_count, ShipTypes.MAX_FLEET_SIZE)
	var max_sensor_r: float = minf(ShipTypes.SENSOR_MAX_RADIUS,
								   ShipTypes.SENSOR_BASE_PATROL + max_total * ShipTypes.SENSOR_PER_SHIP_PATROL)
	var margin := 20.0
	var offset := max_sensor_r + 20.0
	# Prefer right side; if that clips, try left, then just clamp
	var panel_pos := waypoint + Vector2(offset, -panel_size.y / 2.0)
	if panel_pos.x + panel_size.x + margin > vp_size.x:
		panel_pos.x = waypoint.x - offset - panel_size.x
	panel_pos.x = clamp(panel_pos.x, margin, vp_size.x - panel_size.x - margin)
	panel_pos.y = clamp(panel_pos.y, margin, vp_size.y - panel_size.y - margin)
	main.patrol_panel.position = panel_pos

	main.patrol_panel.visible = true
	main.patrol_mode = false  # Waypoint locked; no more preview movement


static func update_patrol_count_label(main: Node) -> void:
	var f := int(main.patrol_fighter_slider.value)
	var b := int(main.patrol_bomber_slider.value)
	if f + b == 0:
		main.patrol_count_label.text = main._t("patrol_ships_none")
	elif b > 0:
		main.patrol_count_label.text = main._t("patrol_ships_two") % [f, b]
	else:
		main.patrol_count_label.text = main._t("patrol_ships_fighters") % f

	# Distance label: turns from home to waypoint
	if main.patrol_source_system:
		var dist: float = main.patrol_source_system.position.distance_to(main.patrol_waypoint_preview)
		var turns: int = Fleet.calculate_travel_time(dist, f, b)
		main.patrol_dist_label.text = main._t("patrol_waypoint_dist") % turns
	else:
		main.patrol_dist_label.text = ""


static func on_patrol_slider_changed(main: Node, _value: float) -> void:
	update_patrol_count_label(main)
	main.queue_redraw()


## Called when the "Confirm" button in the patrol panel is pressed.
## Dispatches the patrol fleet.
static func on_patrol_confirm_pressed(main: Node) -> void:
	if not main.patrol_source_system:
		main.patrol_panel.visible = false
		return
	var sys: StarSystem = main.patrol_source_system
	var fighters := int(main.patrol_fighter_slider.value)
	var bombers := int(main.patrol_bomber_slider.value)
	if fighters + bombers <= 0:
		main.patrol_panel.visible = false
		return
	# Clamp to available ships
	fighters = min(fighters, sys.fighter_count)
	bombers = min(bombers, sys.bomber_count)
	if fighters + bombers <= 0:
		main.patrol_panel.visible = false
		return

	# Deduct from system
	sys.fighter_count -= fighters
	sys.bomber_count -= bombers

	# Create patrol fleet
	var home_pos: Vector2 = sys.position
	var dist: float = home_pos.distance_to(main.patrol_waypoint_preview)
	var fleet := Fleet.new(main.current_player, fighters, sys.system_id, -1,
						   main.current_turn, dist, bombers)
	fleet.is_patrol = true
	fleet.waypoint = main.patrol_waypoint_preview
	fleet.outbound = true
	fleet.cyclic = main.patrol_cyclic_check.button_pressed
	main.fleets_in_transit.append(fleet)
	main._game_logger.log_fleet_sent(main.current_turn, main.current_player, false,
		sys.system_id, -1, fighters, bombers, -1, 0, "patrol")

	# MP: notify server (local fleet is optimistic, reconciled by the next server state).
	if main._network_backend != null:
		main._network_backend.send_patrol(sys.system_id, main.patrol_waypoint_preview, fighters, bombers, fleet.cyclic)
	elif main._is_hotseat():  # FUT-46 H2
		main._queue_hotseat_order({"type": "patrol", "source": sys.system_id,
			"waypoint_x": main.patrol_waypoint_preview.x, "waypoint_y": main.patrol_waypoint_preview.y,
			"fighters": fighters, "bombers": bombers, "cyclic": fleet.cyclic})

	main.patrol_panel.visible = false
	main.patrol_source_system = null

	# Refresh UI
	main._show_owned_system_info(sys)
	main._update_fog_of_war()
	main.queue_redraw()


## Called when the "Cancel" button in the patrol panel is pressed.
static func on_patrol_cancel_pressed(main: Node) -> void:
	main.patrol_panel.visible = false
	main.patrol_source_system = null
	main.patrol_mode = false
	main.queue_redraw()


## Called when the "Intercept" button in the action panel is pressed.
static func on_intercept_pressed(main: Node) -> void:
	if not main.selected_system or main.selected_system.owner_id != main.current_player:
		return
	main.intercept_source_system = main.selected_system
	main.intercept_mode = true
	main.action_panel.visible = false
	main.intercept_point_preview = main.intercept_source_system.position
	main.system_info_label.text = main._t("intercept_hint_start")
	main.queue_redraw()


## Opens the intercept configuration panel at the locked intercept point.
static func open_intercept_panel(main: Node, point: Vector2) -> void:
	if not main.intercept_source_system:
		return
	var sys: StarSystem = main.intercept_source_system
	var has_fighters: bool = sys.fighter_count > 0
	main.intercept_fighter_label.visible = has_fighters
	main.intercept_fighter_slider.visible = has_fighters
	if has_fighters:
		main.intercept_fighter_slider.max_value = sys.fighter_count
		main.intercept_fighter_slider.value = sys.fighter_count
	else:
		main.intercept_fighter_slider.max_value = 0
		main.intercept_fighter_slider.value = 0
	var has_bombers: bool = sys.bomber_count > 0
	main.intercept_bomber_label.visible = has_bombers
	main.intercept_bomber_slider.visible = has_bombers
	if has_bombers:
		main.intercept_bomber_slider.max_value = sys.bomber_count
		main.intercept_bomber_slider.value = 0
	else:
		main.intercept_bomber_slider.max_value = 0
		main.intercept_bomber_slider.value = 0
	update_intercept_count_label(main)

	var vp_size: Vector2 = main.get_viewport().get_visible_rect().size
	var panel_size: Vector2 = main.intercept_panel.size
	if panel_size == Vector2.ZERO:
		panel_size = main.intercept_panel.custom_minimum_size
	var margin := 20.0
	var offset := ShipTypes.INTERCEPT_RADIUS + 60.0
	var panel_pos := point + Vector2(offset, -panel_size.y / 2.0)
	if panel_pos.x + panel_size.x + margin > vp_size.x:
		panel_pos.x = point.x - offset - panel_size.x
	panel_pos.x = clamp(panel_pos.x, margin, vp_size.x - panel_size.x - margin)
	panel_pos.y = clamp(panel_pos.y, margin, vp_size.y - panel_size.y - margin)
	main.intercept_panel.position = panel_pos

	main.intercept_panel.visible = true
	main.intercept_mode = false  # Point locked; no more preview movement


static func update_intercept_count_label(main: Node) -> void:
	var f := int(main.intercept_fighter_slider.value)
	var b := int(main.intercept_bomber_slider.value)
	if f + b == 0:
		main.intercept_count_label.text = main._t("patrol_ships_none")
	elif b > 0:
		main.intercept_count_label.text = main._t("patrol_ships_two") % [f, b]
	else:
		main.intercept_count_label.text = main._t("patrol_ships_fighters") % f
	if main.intercept_source_system:
		var dist: float = main.intercept_source_system.position.distance_to(main.intercept_point_preview)
		var turns: int = Fleet.calculate_intercept_travel_time(dist, f if f > 0 else 1, b)
		main.intercept_dist_label.text = main._t("intercept_point_dist") % [turns, main.current_turn + turns]
	else:
		main.intercept_dist_label.text = ""


static func on_intercept_slider_changed(main: Node, _value: float) -> void:
	update_intercept_count_label(main)
	main.queue_redraw()


## Dispatches the intercept fleet.
static func on_intercept_confirm_pressed(main: Node) -> void:
	if not main.intercept_source_system:
		main.intercept_panel.visible = false
		return
	var sys: StarSystem = main.intercept_source_system
	var fighters := int(main.intercept_fighter_slider.value)
	var bombers  := int(main.intercept_bomber_slider.value)
	fighters = min(fighters, sys.fighter_count)
	bombers  = min(bombers,  sys.bomber_count)
	if fighters + bombers <= 0:
		main.intercept_panel.visible = false
		return

	sys.fighter_count -= fighters
	sys.bomber_count  -= bombers

	var dist: float = sys.position.distance_to(main.intercept_point_preview)
	var fleet := Fleet.new(main.current_player, fighters, sys.system_id, -1,
						   main.current_turn, dist, bombers)
	fleet.is_intercept    = true
	fleet.intercept_point = main.intercept_point_preview
	# EF-20a: intercepts travel faster than a normal fleet — recompute arrival at the boosted speed.
	fleet.arrival_turn = main.current_turn + Fleet.calculate_intercept_travel_time(dist, fighters, bombers)
	main.fleets_in_transit.append(fleet)
	main._game_logger.log_fleet_sent(main.current_turn, main.current_player, false,
		sys.system_id, -1, fighters, bombers, -1, 0, "intercept")

	# MP: notify server (local fleet is optimistic, reconciled by the next server state).
	if main._network_backend != null:
		main._network_backend.send_intercept(sys.system_id, main.intercept_point_preview, fighters, bombers)
	elif main._is_hotseat():  # FUT-46 H2
		main._queue_hotseat_order({"type": "intercept", "source": sys.system_id,
			"point_x": main.intercept_point_preview.x, "point_y": main.intercept_point_preview.y,
			"fighters": fighters, "bombers": bombers})

	main.intercept_panel.visible = false
	main.intercept_source_system = null

	main._show_owned_system_info(sys)
	main._update_fog_of_war()
	main.queue_redraw()


static func on_intercept_cancel_pressed(main: Node) -> void:
	main.intercept_panel.visible = false
	main.intercept_source_system = null
	main.intercept_mode = false
	main.queue_redraw()


## Draw patrol route dashed lines, waypoint markers, fleet positions, and preview line.
## Called from PatrolOverlay._draw() — draws on canvas node `c` (z_index=5, above stars).
static func draw_patrol_routes(c: Node2D, main: Node) -> void:
	if main.server_mode or not main.game_started:
		return
	const DASH_LEN := 10.0
	const GAP_LEN := 6.0
	const LINE_W := 2.0

	# Draw existing patrol routes visible to current player
	for fleet: Fleet in main.fleets_in_transit:
		if not fleet.is_patrol:
			continue
		if fleet.owner_id != main.current_player:
			continue
		var home_id: int = fleet.source_system_id if fleet.outbound else fleet.target_system_id
		var home_sys: StarSystem = main._find_system_node(home_id)
		if home_sys == null:
			continue
		var home_pos: Vector2 = home_sys.position
		var wp: Vector2 = fleet.waypoint
		var pcolor: Color = main.players[fleet.owner_id].color
		var is_hovered: bool = (main.hovered_patrol_fleet == fleet)
		var route_alpha: float = 0.7 if fleet.cyclic else 0.4
		var line_color := Color(pcolor.r, pcolor.g, pcolor.b, route_alpha)

		_draw_dashed_line_on(c, home_pos, wp, line_color, DASH_LEN, GAP_LEN, LINE_W)

		# ── Waypoint marker ────────────────────────────────────────────────
		# Cyclic = filled circle (●), one-shot = ring (◎, outer + inner cutout)
		var wp_fill_alpha: float = 0.85 if fleet.cyclic else 0.5
		if is_hovered:
			wp_fill_alpha = 1.0
		var wp_fill  := Color(pcolor.r, pcolor.g, pcolor.b, wp_fill_alpha)
		var wp_rim   := Color(1.0, 1.0, 1.0, 0.9 if is_hovered else 0.6)
		c.draw_circle(wp, DrawScale.r(c, PATROL_WP_RADIUS + 2.0), wp_rim)
		c.draw_circle(wp, DrawScale.r(c, PATROL_WP_RADIUS), wp_fill)
		if not fleet.cyclic:
			# Hollow centre for one-shot: cut out with background color approximation
			c.draw_circle(wp, DrawScale.r(c, PATROL_WP_RADIUS * 0.5), Color(0.08, 0.08, 0.12, 1.0))

		# ── Current fleet position marker ──────────────────────────────────
		var seg: Dictionary = main._get_fleet_segment(fleet)
		if not seg.is_empty():
			var fleet_pos: Vector2 = seg["end"]
			var travel_dir: Vector2
			if fleet.outbound:
				travel_dir = (wp - home_pos).normalized()
			else:
				travel_dir = (home_pos - wp).normalized()
			if travel_dir == Vector2.ZERO:
				travel_dir = Vector2.RIGHT
			var perp := Vector2(-travel_dir.y, travel_dir.x)
			var tip  := fleet_pos + travel_dir * PATROL_SHIP_SIZE
			var bl   := fleet_pos - travel_dir * (PATROL_SHIP_SIZE * 0.4) + perp * (PATROL_SHIP_SIZE * 0.55)
			var br   := fleet_pos - travel_dir * (PATROL_SHIP_SIZE * 0.4) - perp * (PATROL_SHIP_SIZE * 0.55)
			c.draw_colored_polygon(PackedVector2Array([tip, bl, br]), Color(pcolor.r, pcolor.g, pcolor.b, 0.85))
			c.draw_polyline(PackedVector2Array([tip, bl, br, tip]), Color(1, 1, 1, 0.5), DrawScale.w(c, 1.0))

			# Sensor range circles — only when this patrol is selected
			if main.selected_patrol_fleet == fleet:
				var total_ships: int = fleet.fighter_count + fleet.bomber_count
				var sensor_r: float = minf(ShipTypes.SENSOR_MAX_RADIUS,
									  ShipTypes.SENSOR_BASE_PATROL + total_ships * ShipTypes.SENSOR_PER_SHIP_PATROL)
				c.draw_circle(fleet_pos, sensor_r, Color(pcolor.r, pcolor.g, pcolor.b, 0.07))
				c.draw_arc(fleet_pos, sensor_r, 0.0, TAU, 48,
						   Color(pcolor.r, pcolor.g, pcolor.b, 0.25), DrawScale.w(c, 1.5))
				# Inner detail zone: exact enemy counts visible within this radius
				var detail_r: float = sensor_r * ShipTypes.PATROL_DETAIL_RATIO
				c.draw_arc(fleet_pos, detail_r, 0.0, TAU, 32,
						   Color(pcolor.r, pcolor.g, pcolor.b, 0.6), DrawScale.w(c, 1.5))

	# Draw persistent intercept markers (remain until combat report is dismissed)
	for m in main._pending_intercept_markers:
		var ip: Vector2 = m["pos"]
		var pid: int = m["owner_id"]
		var pcolor: Color = main.players[pid].color if pid >= 0 and pid < main.players.size() else Color(1, 1, 1)
		c.draw_circle(ip, ShipTypes.INTERCEPT_RADIUS, Color(pcolor.r, pcolor.g, pcolor.b, 0.08))
		c.draw_arc(ip, ShipTypes.INTERCEPT_RADIUS, 0.0, TAU, 32, Color(pcolor.r, pcolor.g, pcolor.b, 0.6), DrawScale.w(c, 2.0))
		var r2m := ShipTypes.INTERCEPT_RADIUS * 0.45
		c.draw_line(ip + Vector2(-r2m, -r2m), ip + Vector2(r2m, r2m), Color(pcolor.r, pcolor.g, pcolor.b, 0.8), DrawScale.w(c, 2.5))
		c.draw_line(ip + Vector2(r2m, -r2m), ip + Vector2(-r2m, r2m), Color(pcolor.r, pcolor.g, pcolor.b, 0.8), DrawScale.w(c, 2.5))

	# Draw dispatched intercept fleet routes
	for fleet: Fleet in main.fleets_in_transit:
		if not fleet.is_intercept or fleet.owner_id != main.current_player:
			continue
		var home_pos: Vector2 = main._get_entity_position(fleet.source_system_id)
		if home_pos == Vector2.ZERO:
			continue
		var ip: Vector2 = fleet.intercept_point
		var pcolor: Color = main.players[fleet.owner_id].color
		_draw_dashed_line_on(c, home_pos, ip, Color(pcolor.r, pcolor.g, pcolor.b, 0.5), DASH_LEN, GAP_LEN, LINE_W)
		# Intercept radius circle + X marker
		c.draw_circle(ip, ShipTypes.INTERCEPT_RADIUS, Color(pcolor.r, pcolor.g, pcolor.b, 0.06))
		c.draw_arc(ip, ShipTypes.INTERCEPT_RADIUS, 0.0, TAU, 32, Color(pcolor.r, pcolor.g, pcolor.b, 0.4), DrawScale.w(c, 1.5))
		var r2 := ShipTypes.INTERCEPT_RADIUS * 0.45
		c.draw_line(ip + Vector2(-r2, -r2), ip + Vector2(r2, r2), Color(pcolor.r, pcolor.g, pcolor.b, 0.75), DrawScale.w(c, 2.0))
		c.draw_line(ip + Vector2(r2, -r2), ip + Vector2(-r2, r2), Color(pcolor.r, pcolor.g, pcolor.b, 0.75), DrawScale.w(c, 2.0))
		# Arrival turn label
		var font := ThemeDB.fallback_font
		var font_size := 13
		var label_txt := "T%d" % fleet.arrival_turn
		var text_size := font.get_string_size(label_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size)
		c.draw_string(font, ip + Vector2(ShipTypes.INTERCEPT_RADIUS + 4.0, text_size.y * 0.4),
					  label_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, Color(pcolor.r, pcolor.g, pcolor.b, 0.9))
		# Current fleet position triangle
		var seg: Dictionary = main._get_fleet_segment(fleet)
		if not seg.is_empty():
			var fleet_pos: Vector2 = seg["end"]
			var travel_dir := (ip - home_pos).normalized()
			if travel_dir == Vector2.ZERO:
				travel_dir = Vector2.RIGHT
			var perp := Vector2(-travel_dir.y, travel_dir.x)
			var tip := fleet_pos + travel_dir * PATROL_SHIP_SIZE
			var bl  := fleet_pos - travel_dir * (PATROL_SHIP_SIZE * 0.4) + perp * (PATROL_SHIP_SIZE * 0.55)
			var br  := fleet_pos - travel_dir * (PATROL_SHIP_SIZE * 0.4) - perp * (PATROL_SHIP_SIZE * 0.55)
			c.draw_colored_polygon(PackedVector2Array([tip, bl, br]), Color(pcolor.r, pcolor.g, pcolor.b, 0.85))
			c.draw_polyline(PackedVector2Array([tip, bl, br, tip]), Color(1, 1, 1, 0.5), DrawScale.w(c, 1.0))

	# Draw intercept placement preview
	if (main.intercept_mode or main.intercept_panel.visible) and main.intercept_source_system:
		var src: Vector2 = main.intercept_source_system.position
		var dst: Vector2 = main.intercept_point_preview
		var pcolor: Color = main.players[main.current_player].color
		_draw_dashed_line_on(c, src, dst, Color(pcolor.r, pcolor.g, pcolor.b, 0.5), DASH_LEN, GAP_LEN, LINE_W)
		c.draw_circle(dst, ShipTypes.INTERCEPT_RADIUS, Color(pcolor.r, pcolor.g, pcolor.b, 0.06))
		c.draw_arc(dst, ShipTypes.INTERCEPT_RADIUS, 0.0, TAU, 32, Color(pcolor.r, pcolor.g, pcolor.b, 0.55), DrawScale.w(c, 2.0))
		if main.intercept_mode:
			c.draw_circle(dst, DrawScale.r(c, 4.0), Color(pcolor.r, pcolor.g, pcolor.b, 0.8))

	# Draw placement preview line + scan circle
	if (main.patrol_mode or main.patrol_panel.visible) and main.patrol_source_system:
		var src: Vector2 = main.patrol_source_system.position
		var dst: Vector2 = main.patrol_waypoint_preview
		var pcolor: Color = main.players[main.current_player].color
		_draw_dashed_line_on(c, src, dst, Color(pcolor.r, pcolor.g, pcolor.b, 0.5), DASH_LEN, GAP_LEN, LINE_W)
		if main.patrol_mode:
			c.draw_arc(dst, PATROL_WP_RADIUS, 0, TAU, 24, Color(pcolor.r, pcolor.g, pcolor.b, 0.6), DrawScale.w(c, 2.0))
		var total_prev: int
		if main.patrol_mode:
			total_prev = mini(main.patrol_source_system.fighter_count + main.patrol_source_system.bomber_count, ShipTypes.MAX_FLEET_SIZE)
		else:
			total_prev = mini(int(main.patrol_fighter_slider.value) + int(main.patrol_bomber_slider.value), ShipTypes.MAX_FLEET_SIZE)
		if total_prev == 0:
			total_prev = 1
		var scan_r: float = minf(ShipTypes.SENSOR_MAX_RADIUS,
							     ShipTypes.SENSOR_BASE_PATROL + total_prev * ShipTypes.SENSOR_PER_SHIP_PATROL)
		c.draw_circle(dst, scan_r, Color(pcolor.r, pcolor.g, pcolor.b, 0.07))
		c.draw_arc(dst, scan_r, 0.0, TAU, 48, Color(pcolor.r, pcolor.g, pcolor.b, 0.3), DrawScale.w(c, 1.5))
		# Inner detail zone preview
		var detail_r: float = scan_r * ShipTypes.PATROL_DETAIL_RATIO
		c.draw_arc(dst, detail_r, 0.0, TAU, 32, Color(pcolor.r, pcolor.g, pcolor.b, 0.55), DrawScale.w(c, 1.5))

	# Park-carrier placement preview (FUT-38): dashed route + double-ring hold marker.
	# Source is the origin system (new park) or the carrier's current hold point (re-park).
	if main.park_mode and (main.park_source_system or main.park_retask_fleet):
		var src: Vector2 = main.park_source_system.position if main.park_source_system else main.park_retask_fleet.waypoint
		var dst: Vector2 = main.park_point_preview
		var pcolor: Color = main.players[main.current_player].color
		_draw_dashed_line_on(c, src, dst, Color(pcolor.r, pcolor.g, pcolor.b, 0.5), DASH_LEN, GAP_LEN, LINE_W)
		c.draw_arc(dst, PATROL_WP_RADIUS + 3.0, 0, TAU, 28, Color(pcolor.r, pcolor.g, pcolor.b, 0.7), DrawScale.w(c, 2.0))
		c.draw_arc(dst, PATROL_WP_RADIUS - 2.0, 0, TAU, 24, Color(pcolor.r, pcolor.g, pcolor.b, 0.5), DrawScale.w(c, 1.5))
		c.draw_circle(dst, DrawScale.r(c, 3.0), Color(pcolor.r, pcolor.g, pcolor.b, 0.9))

	# ── Own parked carriers (FUT-38): dashed route while inbound, carrier hull glyph, hold ring ──
	for fleet: Fleet in main.fleets_in_transit:
		if not fleet.is_parked or fleet.owner_id != main.current_player:
			continue
		var wp: Vector2 = fleet.waypoint
		var pcolor: Color = main.players[fleet.owner_id].color
		if fleet.is_holding(main.current_turn):
			# Stationary forward base: hold ring + carrier glyph at the waypoint
			c.draw_arc(wp, PATROL_WP_RADIUS + 4.0, 0, TAU, 28, Color(pcolor.r, pcolor.g, pcolor.b, 0.5), DrawScale.w(c, 1.5))
			_draw_carrier_glyph(c, wp, pcolor)
		else:
			# Inbound: dashed route home -> waypoint, faint destination ring, glyph at current position
			var home_pos: Vector2 = main._get_entity_position(fleet.source_system_id)
			if home_pos != Vector2.ZERO:
				_draw_dashed_line_on(c, home_pos, wp, Color(pcolor.r, pcolor.g, pcolor.b, 0.5), DASH_LEN, GAP_LEN, LINE_W)
			c.draw_arc(wp, PATROL_WP_RADIUS, 0, TAU, 24, Color(pcolor.r, pcolor.g, pcolor.b, 0.3), DrawScale.w(c, 1.5))
			var seg: Dictionary = main._get_fleet_segment(fleet)
			_draw_carrier_glyph(c, seg["end"] if not seg.is_empty() else wp, pcolor)

	# ── Own reload fleets (FUT-38): dashed route to the carrier hold point + position marker ──
	for fleet: Fleet in main.fleets_in_transit:
		if not fleet.is_reload or fleet.owner_id != main.current_player:
			continue
		var pcolor: Color = main.players[fleet.owner_id].color
		var home_pos: Vector2 = main._get_entity_position(fleet.source_system_id)
		if home_pos != Vector2.ZERO:
			_draw_dashed_line_on(c, home_pos, fleet.waypoint, Color(pcolor.r, pcolor.g, pcolor.b, 0.4), DASH_LEN, GAP_LEN, LINE_W)
		var rseg: Dictionary = main._get_fleet_segment(fleet)
		if not rseg.is_empty():
			c.draw_circle(rseg["end"], DrawScale.r(c, 4.0), Color(pcolor.r, pcolor.g, pcolor.b, 0.85))
			c.draw_arc(rseg["end"], 5.5, 0, TAU, 16, Color(1, 1, 1, 0.5), DrawScale.w(c, 1.0))


## FUT-38: draw a carrier glyph — a rounded hull (ellipse) with a white deck stripe, in player color.
## Distinct from the patrol dot, intercept X and station diamond so a parked carrier reads at a glance.
static func _draw_carrier_glyph(c: Node2D, pos: Vector2, pcolor: Color) -> void:
	const HULL_W := 9.0
	const HULL_H := 5.5
	var hull := PackedVector2Array()
	for i in range(16):
		var a := TAU * i / 16.0
		hull.append(pos + Vector2(cos(a) * HULL_W, sin(a) * HULL_H))
	c.draw_colored_polygon(hull, Color(pcolor.r, pcolor.g, pcolor.b, 0.9))
	var outline := hull.duplicate()
	outline.append(hull[0])
	c.draw_polyline(outline, Color(1, 1, 1, 0.7), DrawScale.w(c, 1.0))
	# Flight-deck stripe
	c.draw_line(pos + Vector2(-HULL_W * 0.7, 0), pos + Vector2(HULL_W * 0.7, 0), Color(1, 1, 1, 0.6), DrawScale.w(c, 1.0))


## Draw a dashed line on canvas node `c`.
static func _draw_dashed_line_on(c: Node2D, from: Vector2, to: Vector2, color: Color,
					  dash_len: float, gap_len: float, width: float) -> void:
	var dir := (to - from)
	var total := dir.length()
	if total < 1.0:
		return
	dir = dir / total
	var step := dash_len + gap_len
	var pos := 0.0
	while pos < total:
		var dash_end: float = min(pos + dash_len, total)
		c.draw_line(from + dir * pos, from + dir * dash_end, color, DrawScale.w(c, width))
		pos += step
