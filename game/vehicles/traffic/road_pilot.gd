class_name RoadPilot
extends Node
## Drives a real vehicle along the lanes to a target with throttle, brake and
## steering: missions, police, and ambient cars after a collision. Styles:
## &"calm" keeps the limit, &"fast" hurries, &"chase" takes the shortest line.

signal arrived

const PACE: Dictionary = {&"calm": 0.85, &"fast": 1.35, &"chase": 1.75}
const SIDE_GRIP: Dictionary = {&"calm": 2.4, &"fast": 4.2, &"chase": 5.5}
const ARRIVE: float = 6.0
const LOOK_SECONDS: float = 0.12

var vehicle: Vehicle
var target: Vector3
var style: StringName = &"calm"
## Keeps driving to random places instead of stopping (ambient cars).
var wanders: bool = false
var line: PackedVector3Array = PackedVector3Array()

var _limits: PackedFloat32Array = PackedFloat32Array()
var _at: int = 0
var _look: float = 0.0
var _free: float = INF
var _still: float = 0.0
var _back: float = 0.0
var _pause: float = 0.0
var _done: bool = false


static func attach(car: Vehicle, goal: Vector3, new_style: StringName) -> RoadPilot:
	if is_instance_valid(car.pilot):
		car.pilot.queue_free()
	var pilot := RoadPilot.new()
	pilot.name = "RoadPilot"
	pilot.vehicle = car
	pilot.style = new_style
	car.pilot = pilot
	car.add_child(pilot)
	pilot.retarget(goal)
	car.set_physical()
	return pilot


## Lane points from one place to another: roads joined by their turns.
static func route(from: Vector3, heading: Vector3, to: Vector3) -> Array:
	var map := LaneMap.shared()
	var points := PackedVector3Array()
	var limits := PackedFloat32Array()
	var lane := map.nearest(from, heading)
	var goal := map.nearest(to)
	if lane == null or goal == null:
		return [PackedVector3Array([from, to]), PackedFloat32Array([10.0, 10.0])]
	if lane.edge != goal.edge:
		var path := map.graph.find_path(map.graph.nodes[lane.node], to)
		for i in range(1, path.size()):
			var edge := map.graph.edge_between(int(path[i - 1]), int(path[i]))
			if edge == null or edge == lane.edge:
				continue
			_lay(lane, points, limits)
			var next := map.road(edge, edge.a == int(path[i - 1]), edge.lanes_per_direction - 1)
			var turn := map.join(lane, next)
			if turn != null:
				_lay(turn, points, limits)
			lane = next
	_lay(lane, points, limits)
	return [points, limits]


static func _lay(lane: TrafficLane, points: PackedVector3Array, limits: PackedFloat32Array) -> void:
	var steps := maxi(ceili(lane.length / 7.0), 1)
	for i in steps + 1:
		points.append(lane.place(lane.length * i / steps))
		limits.append(lane.limit)


func retarget(goal: Vector3) -> void:
	target = goal
	_done = false
	var found := route(vehicle.global_position, -vehicle.global_basis.z, goal)
	line = found[0]
	_limits = found[1]
	_at = _closest(0, line.size())


func pause(seconds: float) -> void:
	_pause = seconds


func stop() -> void:
	if is_instance_valid(vehicle):
		vehicle.set_controls(0.0, 0.0, 1.0, 0.6)
		if vehicle.pilot == self:
			vehicle.pilot = null
	queue_free()


func _physics_process(delta: float) -> void:
	if not is_instance_valid(vehicle) or vehicle.health <= 0.0:
		return
	if _pause > 0.0 or _done:
		_pause -= delta
		vehicle.set_controls(0.0, 0.0, 1.0, 0.0)
		return
	_look -= delta
	if _look <= 0.0:
		_look = LOOK_SECONDS
		_free = _clear_way()
	var here := vehicle.global_position
	_at = _closest(_at, _at + 8)
	if _finished(here):
		return
	var speed := -vehicle.linear_velocity.dot(vehicle.global_basis.z)
	if _back > 0.0:
		_back -= delta
		vehicle.set_controls(-0.6, -signf(_angle(9.0)) * 0.7, 0.0, 0.0)
		return
	var angle := _angle(5.0 + absf(speed) * 0.55)
	var wanted := _wanted_speed()
	if style != &"chase" or _free < 5.0:
		wanted = minf(wanted, sqrt(maxf(2.0 * 4.0 * (_free - 2.5), 0.0)))
	var error := wanted - speed
	vehicle.set_controls(
		clampf(error * 0.45, 0.0, 1.0),
		clampf(angle * 1.9, -1.0, 1.0),
		clampf(-error * 0.25 - 0.1, 0.0, 1.0),
		0.0
	)
	_watch_stuck(delta, speed, wanted)


func _finished(here: Vector3) -> bool:
	var flat := Vector2(here.x - target.x, here.z - target.z).length()
	if flat > ARRIVE and _at < line.size() - 2:
		return false
	if wanders:
		retarget(here + Vector3(randf_range(-700, 700), 0, randf_range(-700, 700)))
		return false
	if style == &"chase":
		return false
	_done = true
	arrived.emit()
	return true


## Steering angle to a point some metres down the line (+ left).
func _angle(distance: float) -> float:
	var aim := target
	if not (style == &"chase" and _direct()):
		aim = line[-1]
		var run := vehicle.global_position.distance_to(line[_at])
		for i in range(_at, line.size() - 1):
			if run >= distance:
				aim = line[i]
				break
			run += line[i].distance_to(line[i + 1])
	var local := vehicle.to_local(aim)
	return atan2(-local.x, -local.z)


func _direct() -> bool:
	return vehicle.global_position.distance_squared_to(target) < 1600.0


## Pace of the style, slower ahead of bends and the end of the line.
func _wanted_speed() -> float:
	if style == &"chase" and _direct():
		return clampf(vehicle.global_position.distance_to(target) * 0.9 + 6.0, 8.0, 30.0)
	var top: float = _limits[_at] * float(PACE[style])
	var grip: float = SIDE_GRIP[style]
	var run := 0.0
	for i in range(_at + 1, mini(_at + 9, line.size() - 1)):
		run += line[i - 1].distance_to(line[i])
		var into := line[i - 1].direction_to(line[i])
		var bend := into.angle_to(line[i].direction_to(line[i + 1]))
		if bend < 0.04:
			continue
		var radius := maxf(line[i].distance_to(line[i + 1]), 2.0) / bend
		top = minf(top, sqrt(grip * radius + 2.0 * 3.0 * run))
	if _at > line.size() - 6 and not wanders and style != &"chase":
		top = minf(top, sqrt(2.0 * 2.0 * vehicle.global_position.distance_to(line[-1])) + 1.0)
	return maxf(top, 3.0)


func _watch_stuck(delta: float, speed: float, wanted: float) -> void:
	if absf(speed) > 0.7 or wanted < 1.0 and style == &"calm":
		_still = 0.0
		return
	_still += delta
	if _still > 2.2:
		_still = 0.0
		_back = 1.6


func _closest(from: int, to: int) -> int:
	var best := INF
	var result := clampi(from, 0, line.size() - 1)
	for i in range(maxi(from, 0), mini(to, line.size())):
		var gap := line[i].distance_squared_to(vehicle.global_position)
		if gap < best:
			best = gap
			result = i
	return result


## Metres to the next person or vehicle in front of the bumper.
func _clear_way() -> float:
	var size := vehicle.spec.size
	var from := vehicle.to_global(Vector3(0.0, 0.7, -size.z * 0.5))
	var reach := 6.0 + vehicle.linear_velocity.length() * 1.3
	var query := PhysicsRayQueryParameters3D.create(
		from,
		from - vehicle.global_basis.z * reach,
		Layers.VEHICLE | Layers.PLAYER | Layers.NPC,
		[vehicle.get_rid()]
	)
	var hit := vehicle.get_world_3d().direct_space_state.intersect_ray(query)
	return INF if hit.is_empty() else from.distance_to(hit["position"])
