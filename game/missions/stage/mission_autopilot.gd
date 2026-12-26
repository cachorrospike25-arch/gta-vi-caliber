class_name MissionAutopilot
extends Node
## Moves a vehicle along a fixed line: boats, race rivals, and any vehicle
## the traffic module has no driver for. It first tries to steer the real
## physics with Vehicle.set_controls(); when that does not move the vehicle
## it becomes a smooth rail, so a scripted trip can never get stuck.

const TRY_SECONDS: float = 2.0
const ACCELERATION: float = 5.0

var vehicle: Vehicle = null
var line: PackedVector3Array = PackedVector3Array()
var cursor: float = 0.0
var speed: float = 12.0
var on_water: bool = false
var on_rail: bool = false

var _current: float = 0.0
var _still: float = 0.0
var _blocked: bool = false
var _look: float = 0.0


static func attach(
	target: Vehicle, points: PackedVector3Array, start: float, target_speed: float
) -> MissionAutopilot:
	var pilot := MissionAutopilot.new()
	pilot.vehicle = target
	pilot.line = points
	pilot.cursor = start
	pilot.speed = target_speed
	target.add_child(pilot)
	return pilot


func release() -> void:
	if is_instance_valid(vehicle):
		vehicle.freeze = false
		vehicle.set_controls(0.0, 0.0, 1.0, 0.0)
		if on_rail:
			vehicle.linear_velocity = -vehicle.global_basis.z * _current
	queue_free()


func _physics_process(delta: float) -> void:
	if line.size() < 2 or not is_instance_valid(vehicle):
		return
	if on_rail:
		_ride_rail(delta)
	else:
		_steer(delta)


func _steer(delta: float) -> void:
	cursor = maxf(cursor, _near_cursor())
	var ahead := MissionRoute.advance(line, cursor, 7.0 + vehicle.linear_velocity.length() * 0.7)
	var aim := vehicle.to_local(ahead[0])
	var angle := atan2(-aim.x, -aim.z)
	var wanted := speed * clampf(1.15 - absf(angle), 0.3, 1.0)
	var error := wanted - vehicle.linear_velocity.length()
	vehicle.set_controls(
		clampf(error * 0.4, 0.0, 1.0), clampf(angle * 1.7, -1.0, 1.0), clampf(-error, 0.0, 1.0), 0.0
	)
	_still = 0.0 if vehicle.linear_velocity.length() > 0.8 else _still + delta
	if _still > TRY_SECONDS:
		on_rail = true
		vehicle.freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
		vehicle.freeze = true


func _ride_rail(delta: float) -> void:
	_look -= delta
	if _look <= 0.0:
		_look = 0.15
		_blocked = _is_blocked()
	var ahead := MissionRoute.advance(line, cursor, 9.0)
	var here := MissionRoute.advance(line, cursor, 0.0)
	var turn: float = (here[2] as Vector3).dot(ahead[2])
	var wanted := 0.0 if _blocked else speed * clampf(turn, 0.35, 1.0)
	_current = move_toward(_current, wanted, ACCELERATION * (2.5 if _blocked else 1.0) * delta)
	var step := MissionRoute.advance(line, cursor, _current * delta)
	cursor = step[1]
	var target: Vector3 = step[0]
	if on_water:
		target.y = sin(Time.get_ticks_msec() * 0.0014) * 0.12
	var direction := (ahead[0] as Vector3) - target
	if direction.length() < 0.5:
		return
	var goal := Basis.looking_at(direction.normalized(), Vector3.UP)
	var basis := vehicle.global_basis.orthonormalized().slerp(goal, clampf(delta * 4.0, 0.0, 1.0))
	vehicle.global_transform = Transform3D(basis, target)


func _near_cursor() -> float:
	var low := maxi(int(cursor) - 1, 0)
	var part := line.slice(low, mini(low + 8, line.size()))
	return low + MissionRoute.closest_cursor(part, vehicle.global_position)


func _is_blocked() -> bool:
	var from := vehicle.global_position + Vector3.UP * 0.8
	var to := from - vehicle.global_basis.z * (4.5 + _current * 0.6)
	var query := PhysicsRayQueryParameters3D.create(
		from, to, Layers.VEHICLE | Layers.PLAYER | Layers.NPC, [vehicle.get_rid()]
	)
	return not vehicle.get_world_3d().direct_space_state.intersect_ray(query).is_empty()
