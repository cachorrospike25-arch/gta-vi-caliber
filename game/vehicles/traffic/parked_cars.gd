class_name ParkedCars
extends RefCounted
## Vehicles at the kerb around the player. Which spot holds which vehicle
## follows from the road alone, so a street looks the same on every visit.

const CAP: Array[int] = [6, 12, 18, 26]
const REACH: float = 130.0
const KEEP: float = 175.0
const SPACING: float = 9.0
## Free metres at both ends of a road (junction, crossing).
const ENDS: float = 26.0
const TYPES: Array[StringName] = [&"street", &"road", &"avenue"]

var _home: Node3D
var _graph: RoadGraph
var _map: LaneMap
## Spot key -> Vehicle
var _taken: Dictionary = {}
## Spots whose vehicle was driven away or destroyed: empty for this session.
var _empty: Dictionary = {}


func _init(home: Node3D, map: LaneMap) -> void:
	_home = home
	_map = map
	_graph = map.graph


## Adds at most one vehicle and lets go of distant ones.
func refresh(center: Vector3) -> void:
	for key: int in _taken.keys():
		var car: Vehicle = _taken[key] if is_instance_valid(_taken[key]) else null
		if car == null or car.has_driver() or car.player_owned or car.health <= 0.0:
			_taken.erase(key)
			_empty[key] = true
		elif car.global_position.distance_to(center) > KEEP:
			_taken.erase(key)
			car.queue_free()
	if _taken.size() < CAP[clampi(int(Settings.value(&"quality")), 0, 3)]:
		_add_one(center)


func clear(center: Vector3, radius: float) -> void:
	for key: int in _taken.keys():
		var car: Vehicle = _taken[key] if is_instance_valid(_taken[key]) else null
		if car != null and car.global_position.distance_to(center) < radius:
			_taken.erase(key)
			_empty[key] = true
			car.queue_free()


func _add_one(center: Vector3) -> void:
	var tile := MapLayout.tile_of(center.x, center.z)
	var seen: Dictionary = {}
	for x in range(-1, 2):
		for y in range(-1, 2):
			for id in _graph.edges_in_tile(tile + Vector2i(x, y)):
				if seen.has(id):
					continue
				seen[id] = true
				if _fill(_graph.edges[id], center):
					return


func _fill(edge: RoadEdge, center: Vector3) -> bool:
	if edge.type not in TYPES or edge.length < ENDS * 2.0 + SPACING:
		return false
	var side := edge.width * 0.5 - 1.25
	if side < LaneMap.lane_side(edge, edge.lanes_per_direction - 1) + 2.0:
		return false
	for slot in int((edge.length - ENDS * 2.0) / SPACING):
		for forward: bool in [true, false]:
			var key := edge.id * 1000 + slot * 2 + int(forward)
			if _taken.has(key) or _empty.has(key) or hash(key * 7919) % 100 > 34:
				continue
			var along := ENDS + (slot + 0.5) * SPACING
			var way := edge.direction(along) * (1.0 if forward else -1.0)
			var at := edge.sample(along) + way.cross(Vector3.UP).normalized() * side
			if at.distance_to(center) > REACH:
				continue
			if Game.world != null and not Game.world.is_ready_at(at):
				continue
			_taken[key] = _park(key, at, atan2(-way.x, -way.z))
			return true
	return false


func _park(key: int, at: Vector3, yaw: float) -> Vehicle:
	var dice := RandomNumberGenerator.new()
	dice.seed = hash(key)
	var region := MapLayout.region_at(at.x, at.z)
	var car := VehicleFactory.create(AmbientTraffic.pick_model(dice, region))
	car.locked = dice.randf() < 0.55
	_home.add_child(car)
	car.global_transform = Transform3D(Basis(Vector3.UP, yaw), at + Vector3.UP * 0.05)
	return car
