class_name Fleet
extends RefCounted

## Represents a fleet traveling between star systems

var owner_id: int
var fighter_count: int
var bomber_count: int
var source_system_id: int
var target_system_id: int
var departure_turn: int
var arrival_turn: int

## Patrol fleet fields (Phase 4a/4d)
## is_patrol: true for patrol fleets that loop A↔W↔A.
## waypoint:  free-space Vector2 target point (world coordinates).
## outbound:  true = flying toward waypoint; false = flying back to home system.
## cyclic:    true = loops indefinitely; false = completes current leg pair then lands.
## Convention: outbound leg uses source_system_id=home, target_system_id=-1;
##             inbound  leg uses source_system_id=-1,    target_system_id=home.
var is_patrol: bool = false
var waypoint:  Vector2 = Vector2.ZERO
var outbound:  bool = true
var cyclic:    bool = true

## Intercept fleet fields (Phase 5a, EF-20)
## is_intercept:     true for one-shot intercept fleets.
## intercept_point:  free-space Vector2 destination (world coordinates).
## Convention: source_system_id=home, target_system_id=-1.
var is_intercept:    bool = false
var intercept_point: Vector2 = Vector2.ZERO

## Raider fleet field (FUT-34)
## spawn_position: world-space origin for fleets that have no source system
## (owner_id == ShipTypes.RAIDER_OWNER_ID, source_system_id == -1).
## Used for blip/segment calculations that need a source position.
var spawn_position: Vector2 = Vector2.ZERO

## Raid mode (FUT-42): true for an outbound raiding fleet — it fights one round on arrival,
## never occupies, and its survivors spawn a normal return fleet to source_system_id.
## The return fleet itself is a normal fleet (is_raid = false).
var is_raid: bool = false

## Legacy constant for backwards compatibility
const TRAVEL_SPEED: float = 150.0


func _init(owner: int, fighters: int, source: int, target: int,
		   current_turn: int, distance: float, bombers: int = 0) -> void:
	owner_id = owner
	fighter_count = fighters
	bomber_count = bombers
	source_system_id = source
	target_system_id = target
	departure_turn = current_turn

	# Calculate arrival turn based on distance and slowest ship
	var speed = get_fleet_speed()
	var travel_time = ceili(distance / speed)
	arrival_turn = current_turn + max(1, travel_time)


## Get the travel speed for this fleet (slowest ship determines speed)
func get_fleet_speed() -> float:
	return ShipTypes.get_fleet_speed(fighter_count, bomber_count)


## Calculate travel time for a given distance
func get_travel_time(distance: float) -> int:
	var speed = get_fleet_speed()
	return max(1, ceili(distance / speed))


## Static method to calculate travel time for a potential fleet
static func calculate_travel_time(distance: float, fighters: int, bombers: int) -> int:
	var speed = ShipTypes.get_fleet_speed(fighters, bombers)
	return max(1, ceili(distance / speed))


func get_turns_remaining(current_turn: int) -> int:
	return max(0, arrival_turn - current_turn)


func has_arrived(current_turn: int) -> bool:
	return current_turn >= arrival_turn


func get_total_ships() -> int:
	return fighter_count + bomber_count


func has_bombers() -> bool:
	return bomber_count > 0


## Calculate fighter morale based on travel time (long travel reduces attack power)
func get_fighter_morale() -> float:
	var travel_time = arrival_turn - departure_turn
	return calculate_fighter_morale(travel_time)


## Static method for morale preview (e.g., in send dialog)
static func calculate_fighter_morale(travel_time: int) -> float:
	var penalty_turns = max(0, travel_time - ShipTypes.FIGHTER_MORALE_THRESHOLD)
	return max(ShipTypes.FIGHTER_MORALE_MIN, 1.0 - penalty_turns * ShipTypes.FIGHTER_MORALE_PENALTY)


func get_info_string(current_turn: int) -> String:
	var turns = get_turns_remaining(current_turn)
	if bomber_count > 0:
		return "%d fighters, %d bombers, arrives in %d turns" % [fighter_count, bomber_count, turns]
	return "%d fighters, arrives in %d turns" % [fighter_count, turns]


func to_dict() -> Dictionary:
	var d := {
		"owner_id": owner_id,
		"fighter_count": fighter_count,
		"bomber_count": bomber_count,
		"source_system_id": source_system_id,
		"target_system_id": target_system_id,
		"departure_turn": departure_turn,
		"arrival_turn": arrival_turn,
	}
	if is_patrol:
		d["is_patrol"] = true
		d["waypoint_x"] = waypoint.x
		d["waypoint_y"] = waypoint.y
		d["outbound"] = outbound
		d["cyclic"] = cyclic
	if is_intercept:
		d["is_intercept"] = true
		d["intercept_point_x"] = intercept_point.x
		d["intercept_point_y"] = intercept_point.y
	if spawn_position != Vector2.ZERO:
		d["spawn_pos_x"] = spawn_position.x
		d["spawn_pos_y"] = spawn_position.y
	if is_raid:
		d["is_raid"] = true
	return d


## Reconstruct a Fleet from a Dictionary (arrival_turn stored directly, no recalculation)
static func from_dict(d: Dictionary) -> Fleet:
	var f = Fleet.new(d["owner_id"], d["fighter_count"], d["source_system_id"],
					  d["target_system_id"], d["departure_turn"], 0.0, d["bomber_count"])
	f.arrival_turn = d["arrival_turn"]
	if d.get("is_patrol", false):
		f.is_patrol = true
		f.waypoint = Vector2(d.get("waypoint_x", 0.0), d.get("waypoint_y", 0.0))
		f.outbound = d.get("outbound", true)
		f.cyclic = d.get("cyclic", true)
	if d.get("is_intercept", false):
		f.is_intercept = true
		f.intercept_point = Vector2(d.get("intercept_point_x", 0.0), d.get("intercept_point_y", 0.0))
	if d.has("spawn_pos_x"):
		f.spawn_position = Vector2(d["spawn_pos_x"], d["spawn_pos_y"])
	if d.get("is_raid", false):
		f.is_raid = true
	return f
