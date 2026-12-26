class_name BoatHull
extends Chassis
## Floating instead of rolling: buoyancy at six points of the waterline, a
## screw with rudder, and a hull that lifts its bow and banks at speed.

const POINTS: Array[Vector2] = [
	Vector2(-0.38, -0.36),
	Vector2(0.38, -0.36),
	Vector2(-0.44, 0.0),
	Vector2(0.44, 0.0),
	Vector2(-0.40, 0.40),
	Vector2(0.40, 0.40),
]

var draft: float = 0.45
var afloat: int = 0

var _water: Script = null
var _level: float = 0.0
var _level_time: float = 0.0


func setup(vehicle: Vehicle, _model: VehicleModel) -> void:
	body = vehicle
	spec = vehicle.spec
	train = Drivetrain.for_spec(spec)
	draft = spec.build.get("draft", 0.45)
	wheelbase = spec.size.z * 0.5
	grip = spec.grip
	braking = spec.braking
	_water = OptionalApi.find(&"WaterSurface")


func tune_springs(_stiff: float = 1.0) -> void:
	pass


func ground_kind() -> StringName:
	return &"water"


## Height of the water at a point, waves included; -INF on land.
func water_at(x: float, z: float) -> float:
	if _water != null:
		var level: float = _water.call(&"height_at", x, z)
		if level > -1000.0:
			return level
	return _level


func tick(delta: float, throttle: float, brake: float, steer: float, _hand: float) -> bool:
	var basis := body.global_basis
	var velocity := body.linear_velocity
	forward_speed = -velocity.dot(basis.z)
	steer_angle = steer
	slide = 0.0
	_level_time -= delta
	if _level_time <= 0.0:
		_level_time = 0.5
		_level = maxf(
			MapLayout.water_level_at(body.global_position.x, body.global_position.z), -4.0
		)
	_float(basis)
	_spin_up(delta, throttle, brake)
	if afloat == 0:
		return false
	var share := afloat / float(POINTS.size())
	_resist(basis, velocity, share)
	_drive_screw(basis, throttle, brake, steer, share)
	return true


func _float(basis: Basis) -> void:
	var size := spec.size
	var each := body.mass * GRAVITY / POINTS.size()
	var damping := 2.0 * sqrt(each / draft * body.mass / POINTS.size()) * 0.55
	var origin := body.global_position
	afloat = 0
	for point in POINTS:
		var arm := basis * Vector3(point.x * size.x, 0.0, point.y * size.z)
		var spot := origin + arm
		var depth := water_at(spot.x, spot.z) - (spot.y - draft)
		if depth <= 0.0:
			continue
		afloat += 1
		var motion := (
			body.linear_velocity
			+ body.angular_velocity.cross(spot - body.global_transform * body.center_of_mass)
		)
		var lift := each * minf(depth / draft, 3.0) - motion.y * damping
		body.apply_force(Vector3.UP * maxf(lift, 0.0), arm)


func _resist(basis: Basis, velocity: Vector3, share: float) -> void:
	var across := velocity.dot(basis.x)
	var along := velocity.dot(basis.z)
	var drag := spec.acceleration / (spec.top_speed * spec.top_speed)
	body.apply_central_force(-basis.x * across * absf(across) * body.mass * 0.35 * share)
	body.apply_central_force(-basis.x * across * body.mass * 1.4 * share)
	body.apply_central_force(-basis.z * along * absf(along) * body.mass * drag * share)
	body.apply_central_force(-basis.z * along * body.mass * 0.05 * share)
	var spin := body.angular_velocity
	body.apply_torque(-spin * body.inertia.y * 1.1 * share)


func _drive_screw(basis: Basis, throttle: float, brake: float, steer: float, share: float) -> void:
	var ahead := -basis.z
	var push := throttle * spec.acceleration
	if train.gear < 0:
		push = -throttle * spec.acceleration * 0.35
	elif brake > 0.05 and forward_speed > 0.5:
		push = -brake * spec.braking * 0.35
	var flat := Vector3(ahead.x, 0.0, ahead.z).normalized()
	body.apply_central_force(flat * push * body.mass * share)
	var speed := clampf(absf(forward_speed) / 9.0, 0.0, 1.0)
	var bite := maxf(speed, throttle * 0.45) * signf(forward_speed + throttle * 3.0)
	var turn := steer / spec.max_steer * bite * float(spec.build.get("turn", 1.3))
	body.apply_torque(Vector3.UP * turn * body.inertia.y * share)
	# Bow up and bank into the turn, as far as the hull planes.
	var plane := clampf(forward_speed / spec.top_speed, 0.0, 1.0)
	var bow: float = spec.build.get("bow_lift", 0.10)
	var pitch := basis.z.y * -1.0
	body.apply_torque(basis.x * (bow * plane * (1.2 - plane) * 2.4 - pitch) * body.inertia.x * 2.5)
	var bank := steer / spec.max_steer * plane * float(spec.build.get("bank", 0.35))
	body.apply_torque(basis.z * (bank - basis.x.y) * body.inertia.z * 6.0)


func _spin_up(delta: float, throttle: float, brake: float) -> void:
	var effort := maxf(throttle, absf(forward_speed) / spec.top_speed * 0.85)
	if train.gear < 0:
		effort = maxf(throttle * 0.6, brake * 0.3)
	var target := lerpf(Drivetrain.IDLE_RPM, train.redline, clampf(effort, 0.0, 1.0))
	train.rpm = lerpf(train.rpm, target, 1.0 - exp(-3.0 * delta))
	train.shifted = false


func reset() -> void:
	pass
