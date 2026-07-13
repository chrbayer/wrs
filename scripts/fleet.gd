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

## Marauder fleet field (FUT-34)
## spawn_position: world-space origin for fleets that have no source system
## (owner_id == ShipTypes.MARAUDER_OWNER_ID, source_system_id == -1).
## Used for blip/segment calculations that need a source position.
var spawn_position: Vector2 = Vector2.ZERO

## Raid mode (FUT-42): true for an outbound raiding fleet — it fights one round on arrival,
## never occupies, and its survivors spawn a normal return fleet to source_system_id.
## The return fleet itself is a normal fleet (is_raid = false).
var is_raid: bool = false

## Carrier (FUT-38): carrier_count is 0 or 1. A carrier fleet moves at fighter speed (bombers
## ride) and its CARGO (bombers + non-escort fighters) arrives at full morale. escort_fighter_count
## is the subset of fighter_count that flies as escort — they keep the travel-morale penalty and
## are the only ships that fight an interceptor. The carrier itself never fights.
var carrier_count: int = 0
var escort_fighter_count: int = 0

## Parked carrier (FUT-38): is_parked marks a carrier fleet that flies to a free-space point
## (waypoint) and HOLDS there indefinitely as a forward staging base, instead of landing/looping.
## Convention: source_system_id=home, target_system_id=-1, waypoint=park point (world coords).
## In transit while current_turn < arrival_turn; holding (stationary at waypoint) once arrived.
## Only carrier fleets park (carrier_count > 0). When attacked its cargo scrambles to defend at a
## malus (CARRIER_SCRAMBLE_DEFENSE, no defender bonus) — never a full escort in the stationary state.
## See FUT-38.
var is_parked: bool = false

## Reload fleet (FUT-38): plain fighters flying from a system to a held carrier to load as cargo.
## Convention: source_system_id = origin system, target_system_id = -1, waypoint = carrier hold point.
## On arrival it merges into the held carrier at `waypoint` (capped at capacity); fighters that do not
## fit, or that arrive after the carrier moved/died, are LOST (as with a station gone on arrival).
## Fighters only (a carrier loads fighters as cargo, not bombers/orbit escort).
var is_reload: bool = false

## Legacy constant for backwards compatibility
const TRAVEL_SPEED: float = 150.0


func _init(owner: int, fighters: int, source: int, target: int,
		   current_turn: int, distance: float, bombers: int = 0,
		   carriers: int = 0, escort_fighters: int = 0) -> void:
	owner_id = owner
	fighter_count = fighters
	bomber_count = bombers
	carrier_count = carriers
	escort_fighter_count = escort_fighters
	source_system_id = source
	target_system_id = target
	departure_turn = current_turn

	# Calculate arrival turn based on distance and slowest ship (carrier ferries at fighter speed)
	var speed = get_fleet_speed()
	var travel_time = ceili(distance / speed)
	arrival_turn = current_turn + max(1, travel_time)


## Get the travel speed for this fleet (slowest ship determines speed; carrier overrides to fighter)
func get_fleet_speed() -> float:
	return ShipTypes.get_fleet_speed(fighter_count, bomber_count, carrier_count)


## Calculate travel time for a given distance
func get_travel_time(distance: float) -> int:
	var speed = get_fleet_speed()
	return max(1, ceili(distance / speed))


## Static method to calculate travel time for a potential fleet (carrier ferries at fighter speed)
static func calculate_travel_time(distance: float, fighters: int, bombers: int, carriers: int = 0) -> int:
	var speed = ShipTypes.get_fleet_speed(fighters, bombers, carriers)
	return max(1, ceili(distance / speed))


## EF-20a: intercept fleets travel faster than a normal fleet (hot pursuit).
static func calculate_intercept_travel_time(distance: float, fighters: int, bombers: int) -> int:
	var speed = ShipTypes.get_fleet_speed(fighters, bombers, 0) * ShipTypes.INTERCEPT_SPEED_MULT
	return max(1, ceili(distance / speed))


func get_turns_remaining(current_turn: int) -> int:
	return max(0, arrival_turn - current_turn)


func has_arrived(current_turn: int) -> bool:
	return current_turn >= arrival_turn


## FUT-38: a parked carrier that has reached its waypoint and is now holding station (stationary
## at waypoint). In transit toward the waypoint it is is_parked but not yet holding.
func is_holding(current_turn: int) -> bool:
	return is_parked and current_turn >= arrival_turn


func get_total_ships() -> int:
	return fighter_count + bomber_count


func has_bombers() -> bool:
	return bomber_count > 0


## Calculate fighter morale based on travel time (long travel reduces attack power).
## FUT-38: in a carrier fleet, carried fighters arrive at full morale; only escort fighters keep
## the travel penalty. Returns the ship-weighted blend across carried + escort fighters.
func get_fighter_morale() -> float:
	var travel_time = arrival_turn - departure_turn
	var base_morale = calculate_fighter_morale(travel_time)
	# EF-20a: intercept fleets rush in hot — an explicit extra malus on top of the travel penalty.
	if is_intercept:
		base_morale = maxf(ShipTypes.FIGHTER_MORALE_MIN, base_morale - ShipTypes.INTERCEPT_MORALE_MALUS)
	if carrier_count <= 0 or fighter_count <= 0:
		return base_morale
	var escort = clampi(escort_fighter_count, 0, fighter_count)
	var carried = fighter_count - escort
	return (carried * 1.0 + escort * base_morale) / float(fighter_count)


## FUT-38: morale of the escort fighters alone (the only ships that fight an interceptor).
## This is the plain travel-morale penalty — the carried-cargo full-morale bonus does not apply.
func get_escort_morale() -> float:
	return calculate_fighter_morale(arrival_turn - departure_turn)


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
	if carrier_count > 0:
		d["carrier_count"] = carrier_count
		d["escort_fighter_count"] = escort_fighter_count
	if is_parked:
		d["is_parked"] = true
		d["waypoint_x"] = waypoint.x
		d["waypoint_y"] = waypoint.y
	if is_reload:
		d["is_reload"] = true
		d["waypoint_x"] = waypoint.x
		d["waypoint_y"] = waypoint.y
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
	if d.get("carrier_count", 0) > 0:
		f.carrier_count = d["carrier_count"]
		f.escort_fighter_count = d.get("escort_fighter_count", 0)
	if d.get("is_parked", false):
		f.is_parked = true
		f.waypoint = Vector2(d.get("waypoint_x", 0.0), d.get("waypoint_y", 0.0))
	if d.get("is_reload", false):
		f.is_reload = true
		f.waypoint = Vector2(d.get("waypoint_x", 0.0), d.get("waypoint_y", 0.0))
	return f
