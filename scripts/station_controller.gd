class_name StationController

## Static controller for space station functions.
## All functions take `main: Node` as the first parameter to access game state.
## Extracted from main.gd to keep it lean.
##
## Entity utility functions (_find_system_node, _get_entity_position, etc.) are
## intentionally kept in main.gd because they are called from many non-station
## code paths. Station functions call them via main.xxx().


## Convert ships to fighter-equivalents (FÄ): 1 bomber = 2 FÄ
static func ships_to_fae(fighters: int, bombers: int) -> int:
	return fighters + bombers * 2


## Count stations owned by a player (including under construction)
static func count_player_stations(main: Node, player_id: int) -> int:
	var count = 0
	for station in main.stations:
		if station["owner_id"] == player_id:
			count += 1
	return count


## Find station at a position (for click detection)
static func find_station_at(main: Node, pos: Vector2) -> int:
	for i in range(main.stations.size()):
		if pos.distance_to(main.stations[i]["position"]) <= main.STATION_CLICK_RADIUS:
			return i
	return -1


## Check if a station is visible to a player
static func is_station_visible_to(main: Node, station: Dictionary, player_id: int) -> bool:
	# Own stations always visible
	if station["owner_id"] == player_id:
		return true
	# Discovered stations are permanently visible
	if player_id in station["discovered_by"]:
		return true
	# Graduated visibility: scan_range + signature_range (SS-09a, SS-10b)
	var signature = get_station_signature_range(main, station)
	if signature > 0:
		for sys in main.systems:
			if sys.owner_id == player_id:
				var detect_range = ShipTypes.STATION_PASSIVE_SCAN_RANGE + signature
				if station["position"].distance_to(sys.position) <= detect_range:
					return true
		for other in main.stations:
			if other["owner_id"] == player_id and other["id"] != station["id"]:
				if other["operative"]:
					var detect_range = UniverseGenerator.MAX_SYSTEM_DISTANCE + signature
					if station["position"].distance_to(other["position"]) <= detect_range:
						return true
				elif other["build_progress"] >= ShipTypes.STATION_PARTIAL_SCAN_MIN_PROGRESS:
					var partial_range = UniverseGenerator.MAX_SYSTEM_DISTANCE * ShipTypes.STATION_PARTIAL_SCAN_MULTIPLIER + signature
					if station["position"].distance_to(other["position"]) <= partial_range:
						return true
	return false


## Get the weapon signature range of a station (graduated visibility SS-09a)
static func get_station_signature_range(main: Node, station: Dictionary) -> float:
	if station["operative"]:
		var garrison = station["fighter_count"] + station["bomber_count"]
		return garrison * ShipTypes.STATION_SIGNATURE_PER_SHIP
	elif station["build_progress"] >= 1:
		return ShipTypes.STATION_BUILD_SIGNATURE
	return 0.0


## Check if a station is in scan range of a player (passive scan)
static func is_station_in_scan_range(main: Node, station: Dictionary, player_id: int) -> bool:
	var station_pos = station["position"]
	# Check distance to any owned system (reduced scan range)
	for system in main.systems:
		if system.owner_id == player_id:
			if station_pos.distance_to(system.position) <= ShipTypes.STATION_PASSIVE_SCAN_RANGE:
				return true
	# Check distance to any owned station (operative = full range, partial build = half range)
	for other in main.stations:
		if other["owner_id"] == player_id and other["id"] != station["id"]:
			if other["operative"]:
				if station_pos.distance_to(other["position"]) <= UniverseGenerator.MAX_SYSTEM_DISTANCE:
					return true
			elif other["build_progress"] >= ShipTypes.STATION_PARTIAL_SCAN_MIN_PROGRESS:
				var partial_range = UniverseGenerator.MAX_SYSTEM_DISTANCE * ShipTypes.STATION_PARTIAL_SCAN_MULTIPLIER
				if station_pos.distance_to(other["position"]) <= partial_range:
					return true
	return false


## Validate station placement position
static func is_valid_station_placement(main: Node, pos: Vector2) -> bool:
	# Check minimum distance to all systems
	for system in main.systems:
		if pos.distance_to(system.position) < UniverseGenerator.MIN_SYSTEM_DISTANCE:
			return false
	# Check minimum distance to all stations
	for station in main.stations:
		if pos.distance_to(station["position"]) < UniverseGenerator.MIN_SYSTEM_DISTANCE:
			return false
	# Must be within FoW visible area (own star or operative station within MAX_SYSTEM_DISTANCE)
	var in_visible = false
	for system in main.systems:
		if system.owner_id == main.current_player:
			if pos.distance_to(system.position) <= UniverseGenerator.MAX_SYSTEM_DISTANCE:
				in_visible = true
				break
	if not in_visible:
		for station in main.stations:
			if station["owner_id"] == main.current_player and station["operative"]:
				if pos.distance_to(station["position"]) <= UniverseGenerator.MAX_SYSTEM_DISTANCE:
					in_visible = true
					break
	if not in_visible:
		return false
	# Check within map bounds (half the star edge margin)
	var vp = main.get_viewport()
	var viewport_size: Vector2 = vp.get_visible_rect().size if vp != null else Vector2(
		ProjectSettings.get_setting("display/window/size/viewport_width"),
		ProjectSettings.get_setting("display/window/size/viewport_height")
	)
	var edge = UniverseGenerator.MIN_SYSTEM_DISTANCE / 2.0
	if pos.x < edge or pos.x > viewport_size.x - edge:
		return false
	if pos.y < edge or pos.y > viewport_size.y - edge:
		return false
	return true


## Create a new station (build marker)
static func place_station(main: Node, pos: Vector2) -> void:
	var station = {
		"id": main.next_station_id,
		"name": "S-%d" % (main.next_station_id + 1),
		"position": pos,
		"owner_id": main.current_player,
		"operative": false,
		"build_progress": 0,
		"material": 0,
		"fighter_count": 0,
		"bomber_count": 0,
		"battery_count": 0,
		"carrier_count": 0,
		"building_battery": false,
		"battery_build_progress": 0,
		"battery_material": 0,
		"building_carrier": false,
		"carrier_build_progress": 0,
		"carrier_material": 0,
		"discovered_by": [main.current_player],
		"node": null,
	}
	main.next_station_id += 1
	main.stations.append(station)

	# Create Area2D for click detection
	create_station_area(main, main.stations.size() - 1)

	main.station_placement_mode = false
	main.system_info_label.text = main._t("station_build_started") % station["name"]
	main.queue_redraw()


## Place a station for a specific player (used by AI)
static func place_station_for_player(main: Node, pos: Vector2, player_id: int) -> void:
	var station = {
		"id": main.next_station_id,
		"name": "S-%d" % (main.next_station_id + 1),
		"position": pos,
		"owner_id": player_id,
		"operative": false,
		"build_progress": 0,
		"material": 0,
		"fighter_count": 0,
		"bomber_count": 0,
		"battery_count": 0,
		"carrier_count": 0,
		"building_battery": false,
		"battery_build_progress": 0,
		"battery_material": 0,
		"building_carrier": false,
		"carrier_build_progress": 0,
		"carrier_material": 0,
		"discovered_by": [player_id],
		"node": null,
	}
	main.next_station_id += 1
	main.stations.append(station)
	create_station_area(main, main.stations.size() - 1)
	main.queue_redraw()


## Create an Area2D node for station click detection
static func create_station_area(main: Node, station_idx: int) -> void:
	var station = main.stations[station_idx]
	var area = Area2D.new()
	area.position = station["position"]
	area.name = "Station_%d" % station["id"]

	var shape = CollisionShape2D.new()
	var circle = CircleShape2D.new()
	circle.radius = main.STATION_CLICK_RADIUS
	shape.shape = circle
	area.add_child(shape)

	area.input_event.connect(main._on_station_input_event.bind(station["id"]))
	area.mouse_entered.connect(main._on_station_hover_started.bind(station["id"]))
	area.mouse_exited.connect(main._on_station_hover_ended.bind(station["id"]))
	area.input_pickable = true

	main.systems_container.add_child(area)
	station["node"] = area


## Handle station input events (bound to station ID, not array index)
static func on_station_input_event(main: Node, _viewport: Node, event: InputEvent, _shape_idx: int, station_id: int) -> void:
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
			var station_idx = main._find_station_by_id(station_id)
			if station_idx < 0:
				return
			if not is_station_visible_to(main, main.stations[station_idx], main.current_player):
				return
			if event.double_click:
				on_station_double_clicked(main, station_idx)
			else:
				on_station_clicked(main, station_idx)


static func on_station_hover_started(main: Node, station_id: int) -> void:
	var station_idx = main._find_station_by_id(station_id)
	if station_idx < 0:
		return
	if main.combat_report_screen.visible:
		return
	if not is_station_visible_to(main, main.stations[station_idx], main.current_player):
		return
	var station = main.stations[station_idx]
	var info = get_station_info_text(main, station)

	# Show travel time if a source is selected
	if main.selected_system or main.selected_station_idx >= 0:
		var source_pos: Vector2
		if main.selected_system:
			source_pos = main.selected_system.position
		else:
			source_pos = main.stations[main.selected_station_idx]["position"]
		var distance = source_pos.distance_to(station["position"])
		var fighter_time = Fleet.calculate_travel_time(distance, 1, 0)
		var bomber_time = Fleet.calculate_travel_time(distance, 1, 1)
		if fighter_time != bomber_time:
			info += main._t("travel_time_two") % [fighter_time, bomber_time]
		else:
			info += main._t("travel_time_one") % fighter_time

	main.system_info_label.text = info


static func on_station_hover_ended(main: Node, _station_id: int) -> void:
	if main.combat_report_screen.visible:
		return
	if main.selected_system and main.selected_system.owner_id == main.current_player:
		main._show_owned_system_info(main.selected_system)
	elif main.selected_station_idx >= 0 and main.stations[main.selected_station_idx]["owner_id"] == main.current_player:
		main.system_info_label.text = get_station_info_text(main, main.stations[main.selected_station_idx])
	else:
		main.system_info_label.text = ""


## Get info text for a station
static func get_station_info_text(main: Node, station: Dictionary) -> String:
	var sname = station.get("name", "Station")
	var text = ""
	if station["owner_id"] == main.current_player:
		if not station["operative"]:
			text = "%s %s" % [sname, main._t("station_building_progress") % [station["build_progress"], ShipTypes.STATION_BUILD_ROUNDS]]
			text += main._t("station_material_suffix") % [station["material"], ShipTypes.STATION_BUILD_PER_ROUND]
			var sig_range = get_station_signature_range(main, station)
			if sig_range > 0:
				text += main._t("station_sig_range") % int(sig_range)
		else:
			text = sname
			var ship_parts: Array[String] = []
			if station["fighter_count"] > 0:
				ship_parts.append("%d F" % station["fighter_count"])
			if station["bomber_count"] > 0:
				ship_parts.append("%d B" % station["bomber_count"])
			if station.get("carrier_count", 0) > 0:  # FUT-38: parked carriers
				ship_parts.append("%d C" % station["carrier_count"])
			if ship_parts.size() > 0:
				text += "  " + " / ".join(ship_parts)
			if station["battery_count"] > 0:
				var bat_label = main._t("station_battery_singular") if station["battery_count"] == 1 else main._t("station_battery_plural")
				text += "  [%d %s]" % [station["battery_count"], bat_label]
			var sig_range = get_station_signature_range(main, station)
			if sig_range > 0:
				text += main._t("station_sig_range") % int(sig_range)
			if station["building_battery"]:
				var target_rounds = station["battery_count"] + 1
				text += "\n" + main._t("prod_battery_status") % [station["battery_build_progress"], target_rounds]
				text += main._t("station_material_suffix") % [station["battery_material"], ShipTypes.STATION_BATTERY_PER_ROUND]
			elif station.get("shield_activating", false):
				text += "\n" + main._t("station_activating_shield_line")
	else:
		var owner_name = main._t("station_unknown_owner")
		if station["owner_id"] >= 0:
			owner_name = main.players[int(station["owner_id"])].player_name
		text = "%s - %s" % [sname, owner_name]
	return text


## Handle station click
static func on_station_clicked(main: Node, station_idx: int) -> void:
	if main.game_ended or main.transition_screen.visible or main.combat_report_screen.visible:
		return
	if main.order_config_panel.visible or main.send_panel.visible:
		return

	var station = main.stations[station_idx]

	# #54: while MP wait-locked, a station click is read-only (select/info) only — none of the
	# mutating continuations below (order mode, shield pairing, send-fleet-from-selected-source)
	# run, matching how a plain left-click on a star already behaves.
	if not main._mp_waiting_lock:
		# Order mode: source/target selection (stations)
		if main.order_mode:
			if main.order_mode_phase == 0:
				if station["owner_id"] != main.current_player:
					main.system_info_label.text = main._t("only_owned")
					return
				main.order_pending_source_id = station["id"] + ShipTypes.STATION_ID_OFFSET
				# Mark source station as selected
				if main.selected_system:
					main.selected_system.set_selected(false)
					main.selected_system = null
				main.selected_station_idx = station_idx
				main.order_mode_phase = 1
				main.system_info_label.text = main._t("click_target")
				return
			elif main.order_mode_phase == 1:
				main._open_order_config(main.order_pending_source_id, station["id"] + ShipTypes.STATION_ID_OFFSET)
				return

		# Shield partner selection mode (source is a star system, target is a station)
		if main.shield_select_source:
			try_activate_shield_mixed_system_to_station(main, main.shield_select_source, station_idx)
			main.shield_select_source = null
			return

		# Shield partner selection mode (source is a station, target is a station)
		if main._station_shield_source_idx >= 0:
			try_activate_shield_mixed_station_to_station(main, main._station_shield_source_idx, station_idx)
			main._station_shield_source_idx = -1
			return

		# If we have a selected source (system or station) with ships, start send fleet
		if main.selected_system and main.selected_system != null:
			if main.selected_system.owner_id == main.current_player and main.selected_system.get_total_ships() > 0:
				start_send_fleet_to_station(main, main.selected_system, station_idx)
				return
		if main.selected_station_idx >= 0 and main.selected_station_idx != station_idx:
			var src = main.stations[main.selected_station_idx]
			if src["owner_id"] == main.current_player and (src["fighter_count"] + src["bomber_count"]) > 0:
				start_send_fleet_station_to_station(main, main.selected_station_idx, station_idx)
				return

	# Toggle selection on same station
	if main.selected_station_idx == station_idx:
		main.selected_station_idx = -1
		main.send_panel.visible = false
		main.station_action_panel.visible = false
		main.show_fleet_arrow = false
		main.queue_redraw()
		main.system_info_label.text = ""
		return

	# Select station (deselect system if any)
	if main.selected_system:
		main.selected_system.set_selected(false)
		main.selected_system = null
	main.selected_station_idx = station_idx
	main.send_panel.visible = false
	main.action_panel.visible = false
	main.station_action_panel.visible = false
	main.show_fleet_arrow = false
	main.queue_redraw()
	main.system_info_label.text = get_station_info_text(main, station)


## Handle station double-click
static func on_station_double_clicked(main: Node, station_idx: int) -> void:
	if main.game_ended or main._map_actions_blocked() or main.combat_report_screen.visible:
		return
	if main.send_panel.visible:
		if main.send_target_station_idx == station_idx:
			main._on_send_max_confirmed()
		return

	# Order mode double-click on target station = instant order
	if main.order_mode and main.order_mode_phase == 1:
		main._create_instant_order(main.order_pending_source_id, main.stations[station_idx]["id"] + ShipTypes.STATION_ID_OFFSET)
		return

	var station = main.stations[station_idx]
	if station["owner_id"] != main.current_player:
		return
	if not station["operative"]:
		return

	# Select station
	if main.selected_system:
		main.selected_system.set_selected(false)
		main.selected_system = null
	main.selected_station_idx = station_idx
	main.action_panel.visible = false
	main.system_info_label.text = get_station_info_text(main, station)
	show_station_action_panel(main, station_idx)


## Show action panel for a station
static func show_station_action_panel(main: Node, station_idx: int) -> void:
	var station = main.stations[station_idx]

	main.station_title_label.text = station.get("name", main._t("station_title"))

	var _station_building = station["building_battery"]
	var _station_batt_max = station["battery_count"] >= ShipTypes.STATION_MAX_BATTERIES
	main.station_battery_btn.disabled = _station_batt_max
	main.station_battery_btn.modulate = main.BTN_ACTIVE if _station_building else (main.BTN_DIM if _station_batt_max else main.BTN_AVAILABLE)
	main.station_battery_btn.text = main._t("build_battery_station") % [station["battery_count"], ShipTypes.STATION_MAX_BATTERIES]

	# FUT-38: carrier build button (created programmatically in main._ready)
	if main.station_carrier_btn:
		var _building_carrier = station.get("building_carrier", false)
		main.station_carrier_btn.disabled = not station["operative"]
		main.station_carrier_btn.modulate = main.BTN_ACTIVE if _building_carrier else (main.BTN_AVAILABLE if station["operative"] else main.BTN_DIM)
		main.station_carrier_btn.text = main._t("build_carrier_station") % station.get("carrier_count", 0)

	var _station_activating = station.get("shield_activating", false)
	var _station_shield_unavailable = not station["operative"] \
		or station["battery_count"] < ShipTypes.SHIELD_MIN_BATTERIES \
		or count_shield_lines_for_station(main, station_idx) >= ShipTypes.MAX_SHIELD_LINES_PER_SYSTEM
	main.station_shield_btn.disabled = _station_shield_unavailable
	main.station_shield_btn.modulate = main.BTN_ACTIVE if _station_activating else (main.BTN_DIM if _station_shield_unavailable else main.BTN_AVAILABLE)
	main.station_shield_btn.text = main._t("activate_shield") % [
		count_shield_lines_for_station(main, station_idx), ShipTypes.MAX_SHIELD_LINES_PER_SYSTEM]

	# Position panel
	var viewport_size = main.get_viewport().get_visible_rect().size
	var panel_size = main.station_action_panel.size
	var margin = 20.0
	var panel_pos = Vector2(
		station["position"].x + 60,
		station["position"].y - panel_size.y / 2.0
	)
	panel_pos.x = clamp(panel_pos.x, margin, viewport_size.x - panel_size.x - margin)
	panel_pos.y = clamp(panel_pos.y, margin + 50, viewport_size.y - panel_size.y - margin)
	main.station_action_panel.position = panel_pos
	main.station_action_panel.visible = true


static func on_station_battery_pressed(main: Node) -> void:
	if main.selected_station_idx < 0:
		return
	var station = main.stations[main.selected_station_idx]
	if station["owner_id"] != main.current_player or not station["operative"]:
		return
	station["building_battery"] = true
	station["battery_build_progress"] = 0
	station["battery_material"] = 0
	# Immediately consume garrison fighters/bombers as build material
	var garrison_fae = ships_to_fae(station["fighter_count"], station["bomber_count"])
	station["battery_material"] += garrison_fae
	station["fighter_count"] = 0
	station["bomber_count"] = 0
	main.system_info_label.text = get_station_info_text(main, station)
	show_station_action_panel(main, main.selected_station_idx)


## FUT-38: start building a carrier at the station. Shares the build slot with batteries.
static func on_station_carrier_pressed(main: Node) -> void:
	if main.selected_station_idx < 0:
		return
	var station = main.stations[main.selected_station_idx]
	if station["owner_id"] != main.current_player or not station["operative"]:
		return
	station["building_battery"] = false  # carrier and battery share the build slot
	station["building_carrier"] = true
	station["carrier_build_progress"] = 0
	station["carrier_material"] = 0
	# Consume garrison fighters/bombers as build material
	station["carrier_material"] += ships_to_fae(station["fighter_count"], station["bomber_count"])
	station["fighter_count"] = 0
	station["bomber_count"] = 0
	main.system_info_label.text = get_station_info_text(main, station)
	show_station_action_panel(main, main.selected_station_idx)


static func on_station_shield_pressed(main: Node) -> void:
	if main.selected_station_idx < 0:
		return
	var station = main.stations[main.selected_station_idx]
	if station["owner_id"] != main.current_player or not station["operative"]:
		return
	if station["battery_count"] < ShipTypes.SHIELD_MIN_BATTERIES:
		return
	main._station_shield_source_idx = main.selected_station_idx
	main.station_action_panel.visible = false
	main.system_info_label.text = main._t("select_shield_partner")


static func on_station_close_pressed(main: Node) -> void:
	main.station_action_panel.visible = false


## Build Station button handler
static func on_build_station_pressed(main: Node) -> void:
	if main.game_ended or main.transition_screen.visible:
		return
	# Toggle off if already in placement mode
	if main.station_placement_mode:
		main.station_placement_mode = false
		main._set_button_highlighted(main.build_station_btn, false)
		main.system_info_label.text = ""
		main.queue_redraw()
		return
	if main._mp_waiting_lock:  # #54: entering placement mode is a mutating flow, toggling off is not
		return
	if count_player_stations(main, main.current_player) >= ShipTypes.MAX_STATIONS_PER_PLAYER:
		main.system_info_label.text = main._t("station_max") % [count_player_stations(main, main.current_player), ShipTypes.MAX_STATIONS_PER_PLAYER]
		return
	main.station_placement_mode = true
	main._set_button_highlighted(main.build_station_btn, true)
	# Deselect current
	if main.selected_system:
		main.selected_system.set_selected(false)
		main.selected_system = null
	main.selected_station_idx = -1
	main.send_panel.visible = false
	main.action_panel.visible = false
	main.station_action_panel.visible = false
	main.system_info_label.text = main._t("station_place_hint")
	main.queue_redraw()


## Count shield lines connected to a station
static func count_shield_lines_for_station(main: Node, station_idx: int) -> int:
	var station_id = main.stations[station_idx]["id"] + ShipTypes.STATION_ID_OFFSET
	var count = 0
	for line in main.shield_lines:
		if line["system_a"] == station_id or line["system_b"] == station_id:
			count += 1
	for act in main.shield_activations:
		if act["system_a"] == station_id or act["system_b"] == station_id:
			count += 1
	return count


## Activate shield: star system source -> station target
static func try_activate_shield_mixed_system_to_station(main: Node, source: StarSystem, target_station_idx: int) -> void:
	var station = main.stations[target_station_idx]
	var station_id = station["id"] + ShipTypes.STATION_ID_OFFSET

	if source.owner_id != main.current_player:
		main.system_info_label.text = main._t("shield_source_own")
		return
	if station["owner_id"] != main.current_player:
		main.system_info_label.text = main._t("shield_target_own")
		return
	if not station["operative"]:
		main.system_info_label.text = main._t("station_target_operative")
		return
	if source.battery_count < ShipTypes.SHIELD_MIN_BATTERIES:
		main.system_info_label.text = main._t("shield_source_bat") % ShipTypes.SHIELD_MIN_BATTERIES
		return
	if station["battery_count"] < ShipTypes.SHIELD_MIN_BATTERIES:
		main.system_info_label.text = main._t("shield_target_bat") % ShipTypes.SHIELD_MIN_BATTERIES
		return
	var distance = source.position.distance_to(station["position"])
	if distance > UniverseGenerator.MAX_SYSTEM_DISTANCE:
		main.system_info_label.text = main._t("shield_too_far")
		return
	if main._count_shield_lines_for_system(source.system_id) >= ShipTypes.MAX_SHIELD_LINES_PER_SYSTEM:
		main.system_info_label.text = main._t("shield_source_max")
		return
	if count_shield_lines_for_station(main, target_station_idx) >= ShipTypes.MAX_SHIELD_LINES_PER_SYSTEM:
		main.system_info_label.text = main._t("shield_target_max")
		return
	if main._shield_line_matches(source.system_id, station_id):
		main.system_info_label.text = main._t("shield_exists")
		return
	if source.production_mode == StarSystem.ProductionMode.SHIELD_ACTIVATE:
		main.system_info_label.text = main._t("shield_source_activating")
		return
	if station.get("shield_activating", false):
		main.system_info_label.text = main._t("shield_target_activating")
		return
	if not main._can_add_shield_structure(source.system_id, station_id, main.current_player):
		main.system_info_label.text = main._t("shield_max_structures") % ShipTypes.MAX_SHIELD_STRUCTURES
		return

	# Activate — MP: notify server (entity IDs; optimistic local state reconciled by next server state)
	if main._network_backend != null:
		main._network_backend.activate_shield(source.system_id, station_id)
	elif main._is_hotseat():  # FUT-46 H2
		main._queue_hotseat_order({"type": "activate_shield", "system_a": source.system_id, "system_b": station_id})
	source.set_production_mode(StarSystem.ProductionMode.SHIELD_ACTIVATE)
	source.shield_activate_partner_id = station_id
	station["shield_activating"] = true
	station["shield_activate_progress"] = 0

	main.shield_activations.append({
		"system_a": source.system_id,
		"system_b": station_id,
		"owner_id": main.current_player,
		"progress": 0
	})
	main.system_info_label.text = main._t("shield_started") % [source.system_name, station.get("name", main._t("station_title"))]
	main.queue_redraw()


## Activate shield: station source -> star system target
static func try_activate_shield_mixed_station_to_system(main: Node, source_station_idx: int, target: StarSystem) -> void:
	var station = main.stations[source_station_idx]
	var station_id = station["id"] + ShipTypes.STATION_ID_OFFSET

	if station["owner_id"] != main.current_player:
		main.system_info_label.text = main._t("shield_source_own")
		return
	if target.owner_id != main.current_player:
		main.system_info_label.text = main._t("shield_target_own")
		return
	if not station["operative"]:
		main.system_info_label.text = main._t("station_source_operative")
		return
	if station["battery_count"] < ShipTypes.SHIELD_MIN_BATTERIES:
		main.system_info_label.text = main._t("shield_source_bat") % ShipTypes.SHIELD_MIN_BATTERIES
		return
	if target.battery_count < ShipTypes.SHIELD_MIN_BATTERIES:
		main.system_info_label.text = main._t("shield_target_bat") % ShipTypes.SHIELD_MIN_BATTERIES
		return
	var distance = station["position"].distance_to(target.position)
	if distance > UniverseGenerator.MAX_SYSTEM_DISTANCE:
		main.system_info_label.text = main._t("shield_too_far")
		return
	if count_shield_lines_for_station(main, source_station_idx) >= ShipTypes.MAX_SHIELD_LINES_PER_SYSTEM:
		main.system_info_label.text = main._t("shield_source_max")
		return
	if main._count_shield_lines_for_system(target.system_id) >= ShipTypes.MAX_SHIELD_LINES_PER_SYSTEM:
		main.system_info_label.text = main._t("shield_target_max")
		return
	if main._shield_line_matches(station_id, target.system_id):
		main.system_info_label.text = main._t("shield_exists")
		return
	if station.get("shield_activating", false):
		main.system_info_label.text = main._t("shield_source_activating")
		return
	if target.production_mode == StarSystem.ProductionMode.SHIELD_ACTIVATE:
		main.system_info_label.text = main._t("shield_target_activating")
		return
	if not main._can_add_shield_structure(station_id, target.system_id, main.current_player):
		main.system_info_label.text = main._t("shield_max_structures") % ShipTypes.MAX_SHIELD_STRUCTURES
		return

	# Activate — MP: notify server (entity IDs; optimistic local state reconciled by next server state)
	if main._network_backend != null:
		main._network_backend.activate_shield(station_id, target.system_id)
	elif main._is_hotseat():  # FUT-46 H2
		main._queue_hotseat_order({"type": "activate_shield", "system_a": station_id, "system_b": target.system_id})
	station["shield_activating"] = true
	station["shield_activate_progress"] = 0
	target.set_production_mode(StarSystem.ProductionMode.SHIELD_ACTIVATE)
	target.shield_activate_partner_id = station_id

	main.shield_activations.append({
		"system_a": station_id,
		"system_b": target.system_id,
		"owner_id": main.current_player,
		"progress": 0
	})
	main.system_info_label.text = main._t("shield_started") % [station.get("name", main._t("station_title")), target.system_name]
	main.queue_redraw()


## Activate shield: station source -> station target
static func try_activate_shield_mixed_station_to_station(main: Node, source_station_idx: int, target_station_idx: int) -> void:
	if source_station_idx == target_station_idx:
		main.system_info_label.text = main._t("shield_same_station")
		return
	var src = main.stations[source_station_idx]
	var tgt = main.stations[target_station_idx]
	var src_id = src["id"] + ShipTypes.STATION_ID_OFFSET
	var tgt_id = tgt["id"] + ShipTypes.STATION_ID_OFFSET

	if src["owner_id"] != main.current_player:
		main.system_info_label.text = main._t("shield_source_own")
		return
	if tgt["owner_id"] != main.current_player:
		main.system_info_label.text = main._t("shield_target_own")
		return
	if not src["operative"] or not tgt["operative"]:
		main.system_info_label.text = main._t("station_both_operative")
		return
	if src["battery_count"] < ShipTypes.SHIELD_MIN_BATTERIES:
		main.system_info_label.text = main._t("shield_source_bat") % ShipTypes.SHIELD_MIN_BATTERIES
		return
	if tgt["battery_count"] < ShipTypes.SHIELD_MIN_BATTERIES:
		main.system_info_label.text = main._t("shield_target_bat") % ShipTypes.SHIELD_MIN_BATTERIES
		return
	var distance = src["position"].distance_to(tgt["position"])
	if distance > UniverseGenerator.MAX_SYSTEM_DISTANCE:
		main.system_info_label.text = main._t("shield_too_far")
		return
	if count_shield_lines_for_station(main, source_station_idx) >= ShipTypes.MAX_SHIELD_LINES_PER_SYSTEM:
		main.system_info_label.text = main._t("shield_source_max")
		return
	if count_shield_lines_for_station(main, target_station_idx) >= ShipTypes.MAX_SHIELD_LINES_PER_SYSTEM:
		main.system_info_label.text = main._t("shield_target_max")
		return
	if main._shield_line_matches(src_id, tgt_id):
		main.system_info_label.text = main._t("shield_exists")
		return
	if src.get("shield_activating", false):
		main.system_info_label.text = main._t("shield_source_activating")
		return
	if tgt.get("shield_activating", false):
		main.system_info_label.text = main._t("shield_target_activating")
		return
	if not main._can_add_shield_structure(src_id, tgt_id, main.current_player):
		main.system_info_label.text = main._t("shield_max_structures") % ShipTypes.MAX_SHIELD_STRUCTURES
		return

	# Activate — MP: notify server (entity IDs; optimistic local state reconciled by next server state)
	if main._network_backend != null:
		main._network_backend.activate_shield(src_id, tgt_id)
	elif main._is_hotseat():  # FUT-46 H2
		main._queue_hotseat_order({"type": "activate_shield", "system_a": src_id, "system_b": tgt_id})
	src["shield_activating"] = true
	src["shield_activate_progress"] = 0
	tgt["shield_activating"] = true
	tgt["shield_activate_progress"] = 0

	main.shield_activations.append({
		"system_a": src_id,
		"system_b": tgt_id,
		"owner_id": main.current_player,
		"progress": 0
	})
	main.system_info_label.text = main._t("shield_started") % [src.get("name", main._t("station_title")), tgt.get("name", main._t("station_title"))]
	main.queue_redraw()


## Start send fleet from system to station
static func start_send_fleet_to_station(main: Node, source: StarSystem, target_station_idx: int) -> void:
	main.send_source_system = source
	main.send_target_system = null
	main.send_source_station_idx = -1
	main.send_target_station_idx = target_station_idx

	# Setup sliders
	main.fighter_slider.max_value = source.fighter_count
	main.fighter_slider.value = ceili(source.fighter_count / 2.0)
	main.bomber_slider.max_value = source.bomber_count
	main.bomber_slider.value = ceili(source.bomber_count / 2.0) if source.bomber_count > 0 else 0
	main.bomber_slider.visible = source.bomber_count > 0

	var bomber_label = main.get_node("HUD/SendPanel/VBox/BomberLabel")
	if bomber_label:
		bomber_label.visible = source.bomber_count > 0

	main.send_panel.visible = true
	main.action_panel.visible = false
	main.station_action_panel.visible = false
	main.show_fleet_arrow = true
	main.queue_redraw()
	position_send_panel_generic(main)
	main._update_send_count_label()
	main._configure_carrier_send_controls()


## Start send fleet from station to station
static func start_send_fleet_station_to_station(main: Node, src_idx: int, tgt_idx: int) -> void:
	var src = main.stations[src_idx]
	main.send_source_system = null
	main.send_target_system = null
	main.send_source_station_idx = src_idx
	main.send_target_station_idx = tgt_idx

	main.fighter_slider.max_value = src["fighter_count"]
	main.fighter_slider.value = ceili(src["fighter_count"] / 2.0)
	main.bomber_slider.max_value = src["bomber_count"]
	main.bomber_slider.value = ceili(src["bomber_count"] / 2.0) if src["bomber_count"] > 0 else 0
	main.bomber_slider.visible = src["bomber_count"] > 0

	var bomber_label = main.get_node("HUD/SendPanel/VBox/BomberLabel")
	if bomber_label:
		bomber_label.visible = src["bomber_count"] > 0

	main.send_panel.visible = true
	main.action_panel.visible = false
	main.station_action_panel.visible = false
	main.show_fleet_arrow = true
	main.queue_redraw()
	position_send_panel_generic(main)
	main._update_send_count_label()
	main._configure_carrier_send_controls()


## Start send fleet from station to system
static func start_send_fleet_from_station(main: Node, src_idx: int, target: StarSystem) -> void:
	var src = main.stations[src_idx]
	main.send_source_system = null
	main.send_target_system = target
	main.send_source_station_idx = src_idx
	main.send_target_station_idx = -1

	main.fighter_slider.max_value = src["fighter_count"]
	main.fighter_slider.value = ceili(src["fighter_count"] / 2.0)
	main.bomber_slider.max_value = src["bomber_count"]
	main.bomber_slider.value = ceili(src["bomber_count"] / 2.0) if src["bomber_count"] > 0 else 0
	main.bomber_slider.visible = src["bomber_count"] > 0

	var bomber_label = main.get_node("HUD/SendPanel/VBox/BomberLabel")
	if bomber_label:
		bomber_label.visible = src["bomber_count"] > 0

	main.send_panel.visible = true
	main.action_panel.visible = false
	main.station_action_panel.visible = false
	main.show_fleet_arrow = true
	main.queue_redraw()
	position_send_panel_generic(main)
	main._update_send_count_label()
	main._configure_carrier_send_controls()


## Get the current send source position (system or station)
static func get_send_source_pos(main: Node) -> Vector2:
	if main.send_source_system:
		return main.send_source_system.position
	if main.send_source_station_idx >= 0:
		return main.stations[main.send_source_station_idx]["position"]
	return Vector2.ZERO


## Get the current send target position (system or station)
static func get_send_target_pos(main: Node) -> Vector2:
	if main.send_target_system:
		return main.send_target_system.position
	if main.send_target_station_idx >= 0:
		return main.stations[main.send_target_station_idx]["position"]
	return Vector2.ZERO


## Get the current send source entity ID (for Fleet)
static func get_send_source_id(main: Node) -> int:
	if main.send_source_system:
		return main.send_source_system.system_id
	if main.send_source_station_idx >= 0:
		return main.stations[main.send_source_station_idx]["id"] + ShipTypes.STATION_ID_OFFSET
	return -1


## Get the current send target entity ID (for Fleet)
static func get_send_target_id(main: Node) -> int:
	if main.send_target_system:
		return main.send_target_system.system_id
	if main.send_target_station_idx >= 0:
		return main.stations[main.send_target_station_idx]["id"] + ShipTypes.STATION_ID_OFFSET
	return -1


## Position send panel generically (for both system and station sources/targets)
static func position_send_panel_generic(main: Node) -> void:
	main._position_panel_near_route(main.send_panel, get_send_source_pos(main), get_send_target_pos(main))


## Process station building each turn
static func process_station_building(main: Node) -> void:
	for station in main.stations:
		if station["owner_id"] < 0:
			continue
		# Station construction
		if not station["operative"]:
			if station["material"] >= ShipTypes.STATION_BUILD_PER_ROUND:
				station["material"] -= ShipTypes.STATION_BUILD_PER_ROUND
				station["build_progress"] += 1
				if station["build_progress"] >= ShipTypes.STATION_BUILD_ROUNDS:
					station["operative"] = true
					station["material"] = 0  # Leftover material is lost
		# Battery construction
		elif station["building_battery"]:
			if station["battery_material"] >= ShipTypes.STATION_BATTERY_PER_ROUND:
				station["battery_material"] -= ShipTypes.STATION_BATTERY_PER_ROUND
				station["battery_build_progress"] += 1
				var target_rounds = station["battery_count"] + 1  # Scales with level
				if station["battery_build_progress"] >= target_rounds:
					station["battery_count"] += 1
					station["building_battery"] = false
					station["battery_build_progress"] = 0
					station["battery_material"] = 0
			# Carrier construction (FUT-38)
			elif station.get("building_carrier", false):
				if station["carrier_material"] >= ShipTypes.CARRIER_BUILD_PER_ROUND:
					station["carrier_material"] -= ShipTypes.CARRIER_BUILD_PER_ROUND
					station["carrier_build_progress"] += 1
					var carrier_rounds := int(ceil(float(ShipTypes.CARRIER_BUILD_COST) / float(ShipTypes.CARRIER_BUILD_PER_ROUND)))
					if station["carrier_build_progress"] >= carrier_rounds:
						station["carrier_count"] = station.get("carrier_count", 0) + 1
						station["building_carrier"] = false
						station["carrier_build_progress"] = 0
						station["carrier_material"] = 0


## Process fleet arrival at a station
static func process_fleet_arrival_at_station(main: Node, fleet: Fleet, station: Dictionary) -> void:
	# FUT-38: carriers always park in the station garrison (never consumed as material)
	if fleet.carrier_count > 0:
		station["carrier_count"] = station.get("carrier_count", 0) + fleet.carrier_count
	# Under construction: ships become material
	if not station["operative"]:
		var fae = ships_to_fae(fleet.fighter_count, fleet.bomber_count)
		station["material"] += fae
		return
	# Operative, building battery: ships become battery material
	if station["building_battery"]:
		var fae = ships_to_fae(fleet.fighter_count, fleet.bomber_count)
		station["battery_material"] += fae
		return
	# Operative, idle: ships join garrison
	station["fighter_count"] += fleet.fighter_count
	station["bomber_count"] += fleet.bomber_count


## Resolve combat at a station (enemy fleet arrival)
static func resolve_station_combat(main: Node, station: Dictionary, arriving_fleets: Dictionary) -> Dictionary:
	var station_owner = station["owner_id"]
	var station_fighters = station["fighter_count"]
	var station_bombers = station["bomber_count"]

	var result = {
		"winner": station_owner,
		"remaining_fighters": station_fighters,
		"remaining_bombers": station_bombers,
		"log": [],
		"conquest_occurred": false,
		"production_damage": 0,
		"battery_kills": 0,
		"battery_fighter_kills": 0,
		"battery_bomber_kills": 0,
		"attacker_fighter_losses": 0,
		"attacker_bomber_losses": 0,
		"defender_fighter_losses": 0,
		"defender_bomber_losses": 0,
		"attacker_fighter_morale": 1.0,
		"stages": []
	}

	# Add friendly reinforcements
	if arriving_fleets.has(station_owner):
		result["remaining_fighters"] += arriving_fleets[station_owner]["fighters"]
		result["remaining_bombers"] += arriving_fleets[station_owner]["bombers"]
		arriving_fleets.erase(station_owner)

	# Build waves HIGHEST-morale-first from each attacker's per-fleet segments (freshest ships lead)
	var waves: Array = []
	for attacker_id in arriving_fleets:
		var force = arriving_fleets[attacker_id]
		var owner_waves = Combat.build_attack_waves(attacker_id, force["fighters"], force["bombers"],
			force.get("morale_segments", []), force["fighter_morale"])
		waves.append_array(owner_waves)

	# Track total pre-battery attacker forces
	var total_pre_fighters = 0
	var total_pre_bombers = 0

	for wave in waves:
		wave["pre_fighters"] = wave["fighters"]
		wave["pre_bombers"] = wave["bombers"]
		wave["bat_fighter_kills"] = 0
		wave["bat_bomber_kills"] = 0
		total_pre_fighters += wave["fighters"]
		total_pre_bombers += wave["bombers"]

	result["total_attacker_fighters"] = total_pre_fighters
	result["total_attacker_bombers"] = total_pre_bombers

	# Battery pre-combat
	if station["battery_count"] > 0 and waves.size() > 0:
		waves.sort_custom(func(a, b):
			return Combat.calculate_attack_power(a["fighters"], a["bombers"], a["fighter_morale"]) > Combat.calculate_attack_power(b["fighters"], b["bombers"], b["fighter_morale"])
		)
		for wave in waves:
			var battery_result = Combat.resolve_battery_combat(station["battery_count"], wave["fighters"], wave["bombers"])
			wave["fighters"] = max(0, wave["fighters"] - battery_result["fighter_kills"])
			wave["bombers"] = max(0, wave["bombers"] - battery_result["bomber_kills"])
			wave["bat_fighter_kills"] = battery_result["fighter_kills"]
			wave["bat_bomber_kills"] = battery_result["bomber_kills"]
			result["battery_kills"] += battery_result["fighter_kills"] + battery_result["bomber_kills"]
			result["battery_fighter_kills"] += battery_result["fighter_kills"]
			result["battery_bomber_kills"] += battery_result["bomber_kills"]
			# Battery kills count as attacker losses (C-18)
			result["attacker_fighter_losses"] += battery_result["fighter_kills"]
			result["attacker_bomber_losses"] += battery_result["bomber_kills"]

		var surviving_waves: Array = []
		for wave in waves:
			if wave["fighters"] + wave["bombers"] > 0:
				surviving_waves.append(wave)
		waves = surviving_waves

	waves.sort_custom(func(a, b):
		return Combat.calculate_attack_power(a["fighters"], a["bombers"], a["fighter_morale"]) > Combat.calculate_attack_power(b["fighters"], b["bombers"], b["fighter_morale"])
	)

	# Process each wave
	for wave in waves:
		var attacker_id = wave["id"]

		if attacker_id == result["winner"]:
			result["remaining_fighters"] += wave["fighters"]
			result["remaining_bombers"] += wave["bombers"]
			continue

		if result["remaining_fighters"] == 0 and result["remaining_bombers"] == 0 and result["winner"] == -1:
			result["winner"] = attacker_id
			result["remaining_fighters"] = wave["fighters"]
			result["remaining_bombers"] = wave["bombers"]
			result["conquest_occurred"] = true
		else:
			var combat_result = Combat.resolve_combat(
				wave["fighters"], wave["bombers"], attacker_id,
				result["remaining_fighters"], result["remaining_bombers"], result["winner"],
				0, wave["fighter_morale"], main.game_defender_bonus
			)
			result["attacker_fighter_losses"] += combat_result.attacker_fighter_losses
			result["attacker_bomber_losses"] += combat_result.attacker_bomber_losses
			result["defender_fighter_losses"] += combat_result.defender_fighter_losses
			result["defender_bomber_losses"] += combat_result.defender_bomber_losses

			if combat_result.winner_id != result["winner"] and combat_result.winner_id != -1:
				if result["winner"] != -1:
					result["conquest_occurred"] = true

			result["winner"] = combat_result.winner_id
			result["remaining_fighters"] = combat_result.remaining_fighters
			result["remaining_bombers"] = combat_result.remaining_bombers

	return result


## Destroy a station (removes from array, frees node)
static func destroy_station(main: Node, station_idx: int) -> void:
	var station = main.stations[station_idx]
	# Save tombstone for loss reports (fleets arriving next turn)
	main.destroyed_stations[station["id"]] = {
		"name": station.get("name", "Station"),
		"position": station["position"]
	}
	if station.has("node") and station["node"]:
		station["node"].queue_free()
	# Remove shield lines connected to this station
	var station_id = station["id"] + ShipTypes.STATION_ID_OFFSET
	main.shield_lines = main.shield_lines.filter(func(l): return l["system_a"] != station_id and l["system_b"] != station_id)
	main.shield_activations = main.shield_activations.filter(func(a): return a["system_a"] != station_id and a["system_b"] != station_id)
	main.stations.remove_at(station_idx)
	# Update all station index references after removal
	if main.selected_station_idx == station_idx:
		main.selected_station_idx = -1
	elif main.selected_station_idx > station_idx:
		main.selected_station_idx -= 1
	if main.send_source_station_idx == station_idx:
		main.send_source_station_idx = -1
	elif main.send_source_station_idx > station_idx:
		main.send_source_station_idx -= 1
	if main.send_target_station_idx == station_idx:
		main.send_target_station_idx = -1
	elif main.send_target_station_idx > station_idx:
		main.send_target_station_idx -= 1
	if main._station_shield_source_idx == station_idx:
		main._station_shield_source_idx = -1
	elif main._station_shield_source_idx > station_idx:
		main._station_shield_source_idx -= 1


## Destroy all stations belonging to a player (on elimination)
static func destroy_player_stations(main: Node, player_id: int) -> void:
	var i = main.stations.size() - 1
	while i >= 0:
		if main.stations[i]["owner_id"] == player_id:
			destroy_station(main, i)
		i -= 1


## Create a loss report for a fleet arriving at a destroyed station (SS-39)
static func create_station_loss_report(main: Node, fleet: Fleet, station_name: String, station_pos: Vector2) -> void:
	var report_data = {
		"system_name": station_name,
		"system_id": -1,
		"report_position": station_pos,
		"is_station_loss": true,
		"fleet_owner_name": main._get_owner_name(fleet.owner_id),
		"lost_fighters": fleet.fighter_count,
		"lost_bombers": fleet.bomber_count,
	}
	if fleet.owner_id >= 0:
		if not main.pending_combat_reports.has(fleet.owner_id):
			main.pending_combat_reports[fleet.owner_id] = []
		main.pending_combat_reports[fleet.owner_id].append(report_data)


## Perform fleet scan for station discovery
static func perform_fleet_scan(main: Node) -> void:
	for fleet in main.fleets_in_transit:
		var fleet_size = fleet.fighter_count + fleet.bomber_count
		if fleet_size <= ShipTypes.STATION_FLEET_SCAN_THRESHOLD:
			continue
		var scan_range = min(ShipTypes.STATION_FLEET_SCAN_MAX,
							max(0, (fleet_size - ShipTypes.STATION_FLEET_SCAN_THRESHOLD) * ShipTypes.STATION_FLEET_SCAN_PER_SHIP))
		if scan_range <= 0:
			continue

		var source_pos = main._get_entity_position(fleet.source_system_id)
		var target_pos = main._get_entity_position(fleet.target_system_id)

		for station in main.stations:
			if station["owner_id"] == fleet.owner_id:
				continue
			if fleet.owner_id in station["discovered_by"]:
				continue
			# Check minimum distance from fleet path to station
			var dist = point_to_segment_distance(station["position"], source_pos, target_pos)
			if dist <= scan_range:
				station["discovered_by"].append(fleet.owner_id)


## Calculate minimum distance from point to line segment (pure static, no main needed)
static func point_to_segment_distance(point: Vector2, seg_start: Vector2, seg_end: Vector2) -> float:
	var seg = seg_end - seg_start
	var seg_len_sq = seg.length_squared()
	if seg_len_sq < 0.001:
		return point.distance_to(seg_start)
	var t = clampf((point - seg_start).dot(seg) / seg_len_sq, 0.0, 1.0)
	var closest = seg_start + seg * t
	return point.distance_to(closest)


## Draw all stations on the map (called from main._draw())
static func draw_stations(main: Node) -> void:
	for station in main.stations:
		draw_single_station(main, station)


## Draw a single station (diamond shape)
static func draw_single_station(main: Node, station: Dictionary) -> void:
	var visible_to_player = is_station_visible_to(main, station, main.current_player)
	if not visible_to_player:
		return

	var pos = station["position"]
	var size = main.STATION_DIAMOND_SIZE
	var color: Color
	var owned = station["owner_id"] == main.current_player

	if station["owner_id"] >= 0 and station["owner_id"] < main.players.size():
		color = main.players[int(station["owner_id"])].color
	else:
		color = Player.get_neutral_color()

	# Under construction: transparent
	if not station["operative"]:
		color.a = 0.5

	# Determine visibility level: in_scan (full intel), signature-only (partial), or remembered (gray)
	var in_scan = is_station_in_scan_range(main, station, main.current_player)
	var signature_only = false
	if not in_scan and not owned:
		# Check if visible via signature (not in scan range, but signature extends detection)
		if not (main.current_player in station.get("discovered_by", [])):
			signature_only = true  # Only visible due to weapon signature
		color = Color(0.5, 0.5, 0.5, 0.5)

	# Draw diamond shape
	var diamond = PackedVector2Array([
		pos + Vector2(0, -size),   # Top
		pos + Vector2(size, 0),    # Right
		pos + Vector2(0, size),    # Bottom
		pos + Vector2(-size, 0),   # Left
	])
	main.draw_colored_polygon(diamond, color)

	# Outline
	var outline_color = color.lightened(0.3)
	outline_color.a = color.a
	for i in range(4):
		main.draw_line(diamond[i], diamond[(i + 1) % 4], outline_color, DrawScale.w(main, 1.5))

	# Selection halo (pulsing cyan, same style as star selection)
	var station_idx = main.stations.find(station)
	if station_idx == main.selected_station_idx and main.selected_station_idx >= 0:
		var pulse_time = fmod(Time.get_ticks_msec() / 1000.0 * 2.0, 1.0)  # 2 cycles/sec
		var pulse = (sin(pulse_time * TAU) + 1.0) / 2.0
		var sel_color = Color(0.0, 0.9, 1.0, 0.8 + pulse * 0.2)
		var halo_base_alpha = 0.3 + pulse * 0.2

		# Solid cyan outline (4px) around diamond
		var halo_offset = 4.0
		var halo_diamond = PackedVector2Array([
			pos + Vector2(0, -(size + halo_offset)),
			pos + Vector2(size + halo_offset, 0),
			pos + Vector2(0, size + halo_offset),
			pos + Vector2(-(size + halo_offset), 0),
		])
		for i in range(4):
			main.draw_line(halo_diamond[i], halo_diamond[(i + 1) % 4], sel_color, DrawScale.w(main, 4.0))

		# Soft glow beyond outline
		var glow_size = 10.0
		for g in range(5):
			var glow_offset = halo_offset + 4.0 + g * (glow_size / 5.0)
			var glow_alpha = (1.0 - float(g) / 5.0) * halo_base_alpha
			var glow_color = Color(0.0, 0.9, 1.0, glow_alpha)
			var glow_diamond = PackedVector2Array([
				pos + Vector2(0, -(size + glow_offset)),
				pos + Vector2(size + glow_offset, 0),
				pos + Vector2(0, size + glow_offset),
				pos + Vector2(-(size + glow_offset), 0),
			])
			for i in range(4):
				main.draw_line(glow_diamond[i], glow_diamond[(i + 1) % 4], glow_color, DrawScale.w(main, 1.5))
		main.queue_redraw()  # Keep animating while selected

	# Build progress indicator (ring around diamond)
	if not station["operative"] and owned:
		var progress = float(station["build_progress"]) / float(ShipTypes.STATION_BUILD_ROUNDS)
		if progress > 0:
			var arc_radius = size + 4
			var arc_points = PackedVector2Array()
			var arc_steps = int(progress * 32)
			for i_step in range(arc_steps + 1):
				var angle = -PI / 2.0 + (float(i_step) / 32.0) * TAU
				arc_points.append(pos + Vector2(cos(angle), sin(angle)) * arc_radius)
			if arc_points.size() > 1:
				main.draw_polyline(arc_points, Color(0, 1, 1, 0.7), DrawScale.w(main, 2.0))

	# Battery build progress indicator (orange arc around operative station)
	if station["operative"] and owned and station.get("building_battery", false):
		var target_rounds = station["battery_count"] + 1
		var bat_progress = float(station["battery_build_progress"]) / float(target_rounds)
		if bat_progress > 0:
			var arc_radius = size + 4
			var arc_points = PackedVector2Array()
			var arc_steps = int(bat_progress * 32)
			for i_step in range(arc_steps + 1):
				var angle = -PI / 2.0 + (float(i_step) / 32.0) * TAU
				arc_points.append(pos + Vector2(cos(angle), sin(angle)) * arc_radius)
			if arc_points.size() > 1:
				main.draw_polyline(arc_points, Color(1.0, 0.7, 0.0, 0.7), DrawScale.w(main, 2.0))

	# Ship count label (above diamond, font size 20, like star Label)
	if owned:
		if station["operative"]:
			var count_text = ""
			if station["fighter_count"] > 0 or station["bomber_count"] > 0:
				if station["bomber_count"] > 0:
					count_text = "%d/%d" % [station["fighter_count"], station["bomber_count"]]
				else:
					count_text = str(station["fighter_count"])
			# Append battery indicator like stars: "10 [2]"
			if station["battery_count"] > 0:
				if count_text != "":
					count_text += " [%d]" % station["battery_count"]
				else:
					count_text = "[%d]" % station["battery_count"]
			if count_text != "":
				main.draw_string(ThemeDB.fallback_font, pos + Vector2(-40, -size - 22), count_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color.WHITE)
	elif in_scan:
		# Enemy station in scan: show "?" for garrison, battery count visible
		var count_text = "?"
		if station["battery_count"] > 0:
			count_text += " [%d]" % station["battery_count"]
		main.draw_string(ThemeDB.fallback_font, pos + Vector2(-40, -size - 22), count_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color.WHITE)
	elif signature_only:
		# Detected via weapon signature only: show "?" without battery info (SS-17b)
		main.draw_string(ThemeDB.fallback_font, pos + Vector2(-40, -size - 22), "?", HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color.WHITE)
	elif main.current_player in station.get("discovered_by", []):
		# Discovered but not in scan: show "?" with "[?]" for batteries
		var count_text = "? [?]"
		main.draw_string(ThemeDB.fallback_font, pos + Vector2(-40, -size - 22), count_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color(0.5, 0.5, 0.5))

	# Name label (below diamond, font size 14, like star NameLabel)
	var sname = station.get("name", "")
	if sname != "":
		main.draw_string(ThemeDB.fallback_font, pos + Vector2(-60, size + 20), sname, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color.WHITE)


## Perform passive scan from own systems and stations to discover enemy stations
static func perform_passive_scan(main: Node, player_id: int) -> void:
	for station in main.stations:
		if station["owner_id"] == player_id:
			continue
		if player_id in station["discovered_by"]:
			continue
		# Check passive scan (scan_range) + weapon signature (signature_range)
		# Detection occurs when distance <= scan_range + signature_range (SS-10b)
		if is_station_in_scan_range(main, station, player_id):
			station["discovered_by"].append(player_id)
			continue
		# If not detected by pure scan, check with additive signature
		var signature = get_station_signature_range(main, station)
		if signature > 0:
			var discovered = false
			for sys in main.systems:
				if sys.owner_id == player_id:
					var detect_range = ShipTypes.STATION_PASSIVE_SCAN_RANGE + signature
					if station["position"].distance_to(sys.position) <= detect_range:
						discovered = true
						break
			if not discovered:
				for other in main.stations:
					if other["owner_id"] == player_id and other["id"] != station["id"]:
						if other["operative"]:
							var detect_range = UniverseGenerator.MAX_SYSTEM_DISTANCE + signature
							if station["position"].distance_to(other["position"]) <= detect_range:
								discovered = true
								break
						elif other["build_progress"] >= ShipTypes.STATION_PARTIAL_SCAN_MIN_PROGRESS:
							var partial_range = UniverseGenerator.MAX_SYSTEM_DISTANCE * ShipTypes.STATION_PARTIAL_SCAN_MULTIPLIER + signature
							if station["position"].distance_to(other["position"]) <= partial_range:
								discovered = true
								break
			if discovered:
				station["discovered_by"].append(player_id)


## Check if player has any stations (for elimination check)
static func player_has_stations(main: Node, player_id: int) -> bool:
	for station in main.stations:
		if station["owner_id"] == player_id:
			return true
	return false


## Process fleet arrivals at stations
static func process_station_fleet_arrivals(main: Node, arriving_at_stations: Dictionary) -> void:
	# Sort station indices in descending order for safe removal during destruction
	var station_indices = arriving_at_stations.keys()
	station_indices.sort()
	station_indices.reverse()

	for station_idx in station_indices:
		var station = main.stations[station_idx]
		var fleets_here: Array = arriving_at_stations[station_idx]
		var old_owner = station["owner_id"]

		var merged = Combat.merge_fleets_by_owner(fleets_here)

		# Friendly fleets: deliver material or reinforce garrison
		if merged.has(old_owner):
			for fleet in fleets_here:
				if fleet.owner_id == old_owner:
					process_fleet_arrival_at_station(main, fleet, station)
			merged.erase(old_owner)

		# Enemy fleets: combat
		if merged.size() > 0:
			# FUT-31: Merge allied attackers into combined groups before combat.
			var attacker_contributions: Dictionary = {}  # rep_id → {pid → {fighters, bombers}}
			var merged_for_combat: Dictionary = {}
			for _atk_id in merged.keys():
				var _placed := false
				for _rep_id in attacker_contributions:
					if main._are_allied(_atk_id, _rep_id):
						merged_for_combat[_rep_id]["fighters"] += merged[_atk_id]["fighters"]
						merged_for_combat[_rep_id]["bombers"]  += merged[_atk_id]["bombers"]
						var _wt: float = merged[_atk_id]["fighters"]
						var _n: float  = merged_for_combat[_rep_id].get("_morale_n", float(attacker_contributions[_rep_id].values()[0]["fighters"]))
						var _old_m: float = merged_for_combat[_rep_id]["fighter_morale"]
						merged_for_combat[_rep_id]["fighter_morale"] = (_old_m * _n + _wt * merged[_atk_id]["fighter_morale"]) / max(_n + _wt, 1.0)
						merged_for_combat[_rep_id]["_morale_n"] = _n + _wt
						merged_for_combat[_rep_id]["morale_segments"].append_array(merged[_atk_id].get("morale_segments", []))
						attacker_contributions[_rep_id][_atk_id] = {
							"fighters": merged[_atk_id]["fighters"], "bombers": merged[_atk_id]["bombers"] }
						_placed = true
						break
				if not _placed:
					merged_for_combat[_atk_id] = merged[_atk_id].duplicate()
					merged_for_combat[_atk_id]["morale_segments"] = merged[_atk_id].get("morale_segments", []).duplicate()
					merged_for_combat[_atk_id]["_morale_n"] = float(merged[_atk_id]["fighters"])
					attacker_contributions[_atk_id] = { _atk_id: {
						"fighters": merged[_atk_id]["fighters"], "bombers": merged[_atk_id]["bombers"] } }
			for _rep_id in merged_for_combat:
				merged_for_combat[_rep_id].erase("_morale_n")

			var result = resolve_station_combat(main, station, merged_for_combat)

			# FUT-31: resolve winner to top contributor if a combined group won
			var effective_winner: int = result["winner"]
			if effective_winner >= 0 and attacker_contributions.has(effective_winner):
				var _grp: Dictionary = attacker_contributions[effective_winner]
				if _grp.size() > 1:
					var _best_pid: int = effective_winner
					var _best_score := -1.0
					for _pid in _grp:
						var _score: float = _grp[_pid]["fighters"] + _grp[_pid]["bombers"] * 1.5
						if _score > _best_score or (_score == _best_score and _pid < _best_pid):
							_best_score = _score
							_best_pid   = _pid
					effective_winner = _best_pid

			# Helper: build combined_attackers array for report
			var _primary_rep: int = result["winner"]
			var _combined_atk: Array = []
			if attacker_contributions.has(_primary_rep) and attacker_contributions[_primary_rep].size() > 1:
				var _grp_c: Dictionary = attacker_contributions[_primary_rep]
				var _tot_f := 0
				var _tot_b := 0
				for _pid in _grp_c:
					_tot_f += _grp_c[_pid]["fighters"]
					_tot_b += _grp_c[_pid]["bombers"]
				var _atk_fl: int = result["attacker_fighter_losses"]
				var _atk_bl: int = result["attacker_bomber_losses"]
				var _rem_fl := _atk_fl
				var _rem_bl := _atk_bl
				var _pid_list: Array = _grp_c.keys()
				for _ci in range(_pid_list.size()):
					var _pid: int = _pid_list[_ci]
					if _ci == _pid_list.size() - 1:
						_combined_atk.append({"player_id": _pid,
							"fighters": _grp_c[_pid]["fighters"], "bombers": _grp_c[_pid]["bombers"],
							"fighter_losses": _rem_fl, "bomber_losses": _rem_bl})
					else:
						var _pfl := roundi(float(_atk_fl) * _grp_c[_pid]["fighters"] / max(_tot_f, 1))
						var _pbl := roundi(float(_atk_bl) * _grp_c[_pid]["bombers"]  / max(_tot_b, 1))
						_pfl = min(_pfl, _rem_fl)
						_pbl = min(_pbl, _rem_bl)
						_combined_atk.append({"player_id": _pid,
							"fighters": _grp_c[_pid]["fighters"], "bombers": _grp_c[_pid]["bombers"],
							"fighter_losses": _pfl, "bomber_losses": _pbl})
						_rem_fl -= _pfl
						_rem_bl -= _pbl

			# Collect all involved attacker player IDs for report distribution
			var all_attacker_ids: Array[int] = []
			for _rep_id in attacker_contributions:
				for _pid in attacker_contributions[_rep_id]:
					if _pid not in all_attacker_ids:
						all_attacker_ids.append(_pid)

			# Apply results
			if result["conquest_occurred"] or (result["winner"] != old_owner and result["winner"] >= 0):
				# Station conquered = destroyed
				var attacker_name: String = main._get_owner_name(effective_winner)
				if _combined_atk.size() > 0:
					var _parts: Array[String] = []
					for _ca in _combined_atk:
						_parts.append(main._get_owner_name(_ca["player_id"]))
					attacker_name = " + ".join(_parts)
				var report_data = {
					"system_name": station.get("name", "Station"),
					"system_id": -1,
					"report_position": station["position"],
					# FUT-48 §4.4: this report goes to BOTH sides, so attributing losses needs ids.
					# Without them a whole class of battle — every station fight — was counted as zero.
					"defender_id": old_owner,
					"attacker_id": all_attacker_ids[0] if not all_attacker_ids.is_empty() else -1,
					"defender_name": main._get_owner_name(old_owner),
					"defender_fighters": station["fighter_count"],
					"defender_bombers": station["bomber_count"],
					"defender_fighter_losses": result["defender_fighter_losses"],
					"defender_bomber_losses": result["defender_bomber_losses"],
					"attacker_name": attacker_name,
					"attacker_fighters": result["total_attacker_fighters"],
					"attacker_bombers": result["total_attacker_bombers"],
					"attacker_fighter_losses": result["attacker_fighter_losses"],
					"attacker_bomber_losses": result["attacker_bomber_losses"],
					"attacker_fighter_morale": result["attacker_fighter_morale"],
					"battery_fighter_kills": result["battery_fighter_kills"],
					"battery_bomber_kills": result["battery_bomber_kills"],
					"winner_name": main._get_owner_name(effective_winner) + " (Station destroyed)",
					"remaining_fighters": result["remaining_fighters"],
					"remaining_bombers": result["remaining_bombers"],
					"batteries_before": station["battery_count"],
					"batteries_after": 0,
					"production_damage": 0,
					"conquest_occurred": true,
					"survivors_lost_fighters": result["remaining_fighters"],
					"survivors_lost_bombers": result["remaining_bombers"],
				}
				if _combined_atk.size() > 0:
					report_data["combined_attackers"] = _combined_atk

				# Report for involved players
				if old_owner >= 0:
					if not main.pending_combat_reports.has(old_owner):
						main.pending_combat_reports[old_owner] = []
					main.pending_combat_reports[old_owner].append(report_data)
				for _pid in all_attacker_ids:
					if _pid >= 0 and _pid != old_owner:
						if not main.pending_combat_reports.has(_pid):
							main.pending_combat_reports[_pid] = []
						main.pending_combat_reports[_pid].append(report_data)

				destroy_station(main, station_idx)
			else:
				# Defender held — create combat report
				station["fighter_count"] = result["remaining_fighters"]
				station["bomber_count"] = result["remaining_bombers"]

				# Primary attacker for report: first rep in merged_for_combat (not owner)
				var attacker_id: int = -1
				for aid in merged_for_combat.keys():
					if aid != old_owner:
						attacker_id = aid
						break
				var attacker_name: String = main._get_owner_name(attacker_id)
				if _combined_atk.size() > 0:
					var _parts: Array[String] = []
					for _ca in _combined_atk:
						_parts.append(main._get_owner_name(_ca["player_id"]))
					attacker_name = " + ".join(_parts)

				var report_data = {
					"system_name": station.get("name", "Station"),
					"system_id": -1,
					"report_position": station["position"],
					# FUT-48 §4.4: this report goes to BOTH sides, so attributing losses needs ids.
					# Without them a whole class of battle — every station fight — was counted as zero.
					"defender_id": old_owner,
					"attacker_id": all_attacker_ids[0] if not all_attacker_ids.is_empty() else -1,
					"defender_name": main._get_owner_name(old_owner),
					"defender_fighters": station["fighter_count"] + result["defender_fighter_losses"],
					"defender_bombers": station["bomber_count"] + result["defender_bomber_losses"],
					"defender_fighter_losses": result["defender_fighter_losses"],
					"defender_bomber_losses": result["defender_bomber_losses"],
					"attacker_name": attacker_name,
					"attacker_fighters": result["total_attacker_fighters"],
					"attacker_bombers": result["total_attacker_bombers"],
					"attacker_fighter_losses": result["attacker_fighter_losses"],
					"attacker_bomber_losses": result["attacker_bomber_losses"],
					"attacker_fighter_morale": result["attacker_fighter_morale"],
					"battery_fighter_kills": result["battery_fighter_kills"],
					"battery_bomber_kills": result["battery_bomber_kills"],
					"winner_name": main._get_owner_name(old_owner),
					"remaining_fighters": result["remaining_fighters"],
					"remaining_bombers": result["remaining_bombers"],
					"batteries_before": station["battery_count"],
					"batteries_after": station["battery_count"],
					"production_damage": 0,
					"conquest_occurred": false
				}
				if _combined_atk.size() > 0:
					report_data["combined_attackers"] = _combined_atk

				if old_owner >= 0:
					if not main.pending_combat_reports.has(old_owner):
						main.pending_combat_reports[old_owner] = []
					main.pending_combat_reports[old_owner].append(report_data)
				for _pid in all_attacker_ids:
					if _pid >= 0 and _pid != old_owner:
						if not main.pending_combat_reports.has(_pid):
							main.pending_combat_reports[_pid] = []
						main.pending_combat_reports[_pid].append(report_data)
