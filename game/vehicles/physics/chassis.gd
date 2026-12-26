class_name Chassis
extends RefCounted
## Raycast suspension and tyre forces for cars and trucks, on the vehicle's
## rigid body. Forces are requested, then cut to what the friction circle of
## each wheel allows, which stays stable at 60 ticks per second.

const GRAVITY: float = 9.81
## Lateral force acts this share of the way from the ground to the mass
## centre: less body roll, no tipping over in normal driving.
const ROLL_RELIEF: float = 0.42
## Part of the weight transfer that remains when driving and braking.
const PITCH_SHARE: float = 0.58
const PROBE_SECONDS: float = 0.18
const CLIMB_RATE: float = 3.2
## Yaw rate (1/s) asked against each radian of sideways slide.
const CATCH_RATE: float = 2.6

var body: Vehicle
var spec: VehicleSpec
var wheels: Array[WheelPoint] = []
var train: Drivetrain

var wheelbase: float = 2.6
var track: float = 1.5
var travel_up: float = 0.10
var droop: float = 0.11
var peak_slip: float = 0.13
var compound: StringName = &"tyre_comfort"
var grip: float = 1.0
var braking: float = 9.0
var brake_front: float = 0.62
var anti_roll: float = 9000.0
var downforce: float = 0.0
## Yaw help 0..1: 1 keeps family cars tidy, low values let sports cars slide.
var stability: float = 0.8
## Share of traction control 0..1; below about 0.7 the tail steps out.
var traction: float = 0.92

var steer_angle: float = 0.0
var on_ground: int = 0
## Grip factor of the ground under the car, weather and tyres included.
var firm: float = 1.0
## Largest slide of any wheel, for sounds and marks.
var slide: float = 0.0
var forward_speed: float = 0.0
var side_slip: float = 0.0

var _query: PhysicsRayQueryParameters3D
var _probe_time: float = 0.0
var _probe_index: int = 0
var _wetness: float = 0.0
var _drive_slip: float = 0.0


func setup(vehicle: Vehicle, model: VehicleModel) -> void:
	body = vehicle
	spec = vehicle.spec
	_query = PhysicsRayQueryParameters3D.new()
	_query.collision_mask = Layers.WORLD | Layers.PROP | Layers.VEHICLE
	_query.exclude = [vehicle.get_rid()]
	_query.hit_from_inside = false
	var spots := model.spots("wheels")
	compound = spec.build.get("tyre", &"tyre_comfort")
	peak_slip = spec.build.get("peak_slip", 0.13)
	stability = spec.build.get("stability", 0.8)
	traction = spec.build.get("traction", 0.92)
	downforce = spec.build.get("downforce", 0.0)
	droop = spec.build.get("droop", 0.11)
	travel_up = spec.build.get("travel", 0.10)
	grip = spec.grip
	braking = spec.braking
	brake_front = spec.build.get("brake_front", 0.62)
	var front_z := INF
	var rear_z := -INF
	for spot: Vector3 in spots:
		front_z = minf(front_z, spot.z)
		rear_z = maxf(rear_z, spot.z)
	wheelbase = rear_z - front_z
	var middle := (front_z + rear_z) * 0.5
	var center := body.center_of_mass
	for spot: Vector3 in spots:
		var wheel := WheelPoint.new()
		wheel.rest = spot
		wheel.radius = spot.y
		wheel.front = spot.z < middle
		wheel.driven = spec.drive == &"all" or (spec.drive == &"front") == wheel.front
		wheel.height = spot.y
		wheel.press = droop
		var lever := (rear_z - center.z) if wheel.front else (center.z - front_z)
		var count := 0
		for other: Vector3 in spots:
			count += 1 if (other.z < middle) == wheel.front else 0
		wheel.static_load = body.mass * GRAVITY * lever / wheelbase / maxf(count, 1.0)
		wheels.append(wheel)
	track = maxf(absf(spots[0].x) * 2.0, 0.6)
	tune_springs()
	train = Drivetrain.for_spec(spec, _drive_share())


## Weight on the driven wheels while pulling away, as a share of the total,
## times what the fitted tyres make of it on dry asphalt.
func _drive_share() -> float:
	var driven := 0.0
	for wheel in wheels:
		driven += wheel.static_load if wheel.driven else 0.0
	var rubber := Tyre.ground_grip(&"asphalt", 0.0, compound)
	var share := driven / (body.mass * GRAVITY) * rubber
	if spec.drive == &"all":
		return rubber
	var transfer := body.center_of_mass.y * PITCH_SHARE / wheelbase * spec.grip * share
	return share + (transfer if spec.drive == &"rear" else -transfer)


## Springs carry the static load at `droop` metres; `stiff` from the kit.
func tune_springs(stiff: float = 1.0) -> void:
	var damping: float = spec.build.get("damping", 0.42)
	for wheel in wheels:
		var share := wheel.static_load / GRAVITY
		wheel.spring = wheel.static_load / droop
		var critical := 2.0 * sqrt(wheel.spring * share)
		wheel.damper_in = critical * damping * 0.8 * sqrt(stiff)
		wheel.damper_out = critical * damping * 1.25 * sqrt(stiff)
	anti_roll = wheels[0].spring * float(spec.build.get("anti_roll", 0.55)) * stiff


## throttle and brake 0..1, steer in radians (+ left), hand 0..1. Returns
## false while no wheel touches anything.
func tick(delta: float, throttle: float, brake: float, steer: float, hand: float) -> bool:
	var basis := body.global_basis
	var velocity := body.linear_velocity
	forward_speed = -velocity.dot(basis.z)
	var flat_side := velocity.dot(basis.x)
	side_slip = atan2(flat_side, absf(forward_speed)) if velocity.length() > 3.0 else 0.0
	steer_angle = steer
	_probe_ground(delta)
	_find_contacts(basis, delta)
	var drive := train.tick(delta, throttle, forward_speed, _drive_slip)
	if on_ground == 0:
		slide = 0.0
		_spin_free(delta, throttle)
		return false
	_apply_wheels(delta, basis, drive, brake, hand)
	_apply_air(velocity)
	_steady(basis, steer, hand)
	return true


# --- contacts -------------------------------------------------------------------------


func _find_contacts(basis: Basis, delta: float) -> void:
	var space := body.get_world_3d().direct_space_state
	var up := basis.y
	var origin := body.global_position
	on_ground = 0
	for wheel in wheels:
		var top := origin + basis * (wheel.rest + Vector3(0.0, travel_up, 0.0))
		var reach := travel_up + droop + wheel.radius
		_query.from = top
		_query.to = top - up * reach
		var hit := space.intersect_ray(_query)
		var before := wheel.press
		wheel.grounded = not hit.is_empty() and (hit["normal"] as Vector3).dot(up) > 0.3
		if not wheel.grounded:
			wheel.press = move_toward(wheel.press, 0.0, delta * 1.6)
			wheel.load = 0.0
			wheel.height = wheel.rest.y + wheel.press - droop
			wheel.slide = 0.0
			continue
		on_ground += 1
		wheel.contact = hit["position"]
		wheel.normal = hit["normal"]
		wheel.collider = hit["collider"]
		wheel.press = _climb(before, reach - top.distance_to(wheel.contact), top, up, delta)
		var rate := clampf((wheel.press - before) / delta, -4.0, 4.0)
		var force := wheel.spring * wheel.press
		force += rate * (wheel.damper_in if rate > 0.0 else wheel.damper_out)
		# Bump stop: hard only for the last centimetres.
		var over := wheel.press - (droop + travel_up * 0.72)
		if over > 0.0:
			force += over * wheel.spring * 7.0
		wheel.load = clampf(force, 0.0, wheel.static_load * 5.5)
		wheel.height = wheel.rest.y + wheel.press - droop
	_link_axles()


## Limits how fast the ground may rise under a wheel, so kerbs feel like the
## edge of a round tyre instead of a hammer.
func _climb(before: float, seen: float, top: Vector3, up: Vector3, delta: float) -> float:
	var rising := (seen - before) / delta
	if rising < CLIMB_RATE:
		return seen
	var arm := top - body.global_transform * body.center_of_mass
	var sinking := -(body.linear_velocity + body.angular_velocity.cross(arm)).dot(up)
	return maxf(before + (CLIMB_RATE + maxf(sinking, 0.0)) * delta, seen - 0.14)


## Anti-roll bars move load from the lifted to the pressed side.
func _link_axles() -> void:
	for i in range(0, wheels.size() - 1, 2):
		var left := wheels[i]
		var right := wheels[i + 1]
		var shift := (left.press - right.press) * anti_roll
		if left.grounded:
			left.load = maxf(left.load + shift, 0.0)
		if right.grounded:
			right.load = maxf(right.load - shift, 0.0)


func _probe_ground(delta: float) -> void:
	_probe_time -= delta
	if _probe_time > 0.0:
		return
	_probe_time = PROBE_SECONDS / wheels.size()
	_probe_index = (_probe_index + 1) % wheels.size()
	var wheel := wheels[_probe_index]
	if wheel.grounded:
		wheel.ground = GroundProbe.kind_at(wheel.contact)
	_wetness = Weather.wetness
	firm = Tyre.ground_grip(wheel.ground, _wetness, compound)


# --- tyres ------------------------------------------------------------------------------


func _apply_wheels(delta: float, basis: Basis, drive: float, brake: float, hand: float) -> void:
	var up := basis.y
	var center := body.global_transform * body.center_of_mass
	var driven_load := 0.0
	for wheel in wheels:
		if wheel.driven:
			driven_load += wheel.load
	slide = 0.0
	var spinning := 0.0
	for wheel in wheels:
		if not wheel.grounded:
			wheel.spin_speed = move_toward(wheel.spin_speed, 0.0, delta * 4.0)
			wheel.spin += wheel.spin_speed * delta
			continue
		var arm := wheel.contact - center
		var motion := body.linear_velocity + body.angular_velocity.cross(arm)
		wheel.steer = _wheel_steer(wheel)
		var heading := (-basis.z).rotated(up, wheel.steer)
		heading = (heading - wheel.normal * heading.dot(wheel.normal)).normalized()
		var side := heading.cross(wheel.normal)
		var along := motion.dot(heading)
		var across := motion.dot(side)
		var ground := Tyre.ground_grip(wheel.ground, _wetness, compound)
		var limit := wheel.load * grip * ground * Tyre.load_factor(wheel.load, wheel.static_load)
		var share := wheel.load / GRAVITY
		var wanted := Vector2.ZERO
		# Across: the slip curve, never more than what stops the motion.
		var angle := atan2(across, absf(along) + 0.6)
		wanted.y = -signf(across) * Tyre.side_curve(angle, peak_slip) * limit
		wanted.y = clampf(
			wanted.y, -absf(across) * share / delta * 0.75, absf(across) * share / delta * 0.75
		)
		if absf(across) < 0.3 and absf(along) < 1.0:
			wanted.y += share * GRAVITY * side.y
		# Along: engine, brakes, rolling drag.
		if wheel.driven and driven_load > 0.0:
			var pull := drive * wheel.load / driven_load
			# Traction control: turning comes first, as far as the car has it.
			var spare := sqrt(maxf(limit * limit - wanted.y * wanted.y, 0.0))
			var cap := lerpf(limit * 1.35, spare * 0.96, traction)
			wanted.x += clampf(pull, -cap, cap)
		var stop := _brake_force(wheel, brake, hand, limit)
		stop += Tyre.rolling_drag(wheel.ground, compound) * wheel.load
		var hold := absf(along) * share / delta * 0.7
		# On a slope the brakes also carry the weight that pulls downhill.
		var slope := share * GRAVITY * -heading.y if brake + hand > 0.1 else 0.0
		if absf(along) < 1.2 and stop > absf(slope):
			wanted.x += -signf(along) * minf(stop, hold) - slope
		else:
			wanted.x += -signf(along) * minf(stop, hold)
		var locked := hand > 0.5 and not wheel.front and absf(along) > 1.0
		if locked:
			# Locked wheel: friction only points against the motion.
			var way := Vector2(along, across).normalized()
			wanted = -way * limit * 0.82
		var given := Tyre.share_grip(wanted, limit)
		var overload := wanted.length() / maxf(limit, 1.0)
		wheel.slide = 0.0
		if locked:
			wheel.slide = clampf(absf(along) / 6.0, 0.0, 1.0)
		elif absf(along) > 2.0 or overload > 1.05:
			var skew := smoothstep(peak_slip * 1.5, peak_slip * 3.4, absf(angle))
			wheel.slide = maxf(skew, smoothstep(1.05, 1.7, overload))
		slide = maxf(slide, wheel.slide)
		_push(wheel, heading * given.x + side * given.y, arm, up)
		# Visual spin follows the ground, plus slip when the engine wins.
		var roll := along / wheel.radius
		if locked:
			roll = 0.0
		elif wheel.driven and wanted.x > limit * 1.02 and absf(drive) > 1.0:
			var extra := (wanted.x / limit - 1.0) * 9.0
			spinning = maxf(spinning, extra)
			roll += signf(drive) * extra / wheel.radius
		wheel.spin_speed = lerpf(wheel.spin_speed, roll, 0.4)
		wheel.spin = fmod(wheel.spin + wheel.spin_speed * delta, TAU)
	_drive_slip = lerpf(_drive_slip, spinning, 0.15)


## Hands the forces of one wheel to the body. `arm` runs from the centre of
## mass to the contact.
func _push(wheel: WheelPoint, force: Vector3, arm: Vector3, up: Vector3) -> void:
	var base := body.global_basis * body.center_of_mass
	var lift := -arm.dot(up) * ROLL_RELIEF
	body.apply_force(force, base + arm + up * lift)
	body.apply_force(wheel.normal * wheel.load, base + arm)


## Ackermann: the inner wheel turns a little more.
func _wheel_steer(wheel: WheelPoint) -> float:
	if not wheel.front:
		return 0.0
	if absf(steer_angle) < 0.02 or absf(wheel.rest.x) < 0.05:
		return steer_angle
	var radius := wheelbase / tan(steer_angle)
	return atan(wheelbase / (radius + wheel.rest.x))


func _brake_force(wheel: WheelPoint, brake: float, hand: float, limit: float) -> float:
	var share := brake_front if wheel.front else 1.0 - brake_front
	var force := body.mass * braking * share * 0.5 * brake * (4.0 / wheels.size())
	# ABS: leaves some grip for steering instead of locking.
	force = minf(force, limit * 0.93)
	if not wheel.front:
		force += body.mass * 3.2 * hand * 0.5
	return force


# --- body --------------------------------------------------------------------------------


func _apply_air(velocity: Vector3) -> void:
	var speed := velocity.length()
	if speed < 0.5:
		return
	body.apply_central_force(-velocity / speed * train.resistance(speed))
	if downforce > 0.0:
		body.apply_central_force(-body.global_basis.y * downforce * speed * speed)


## Gentle yaw correction toward what the front wheels ask for, never more
## than the tyres can follow, and against a tail that steps out too far.
func _steady(basis: Basis, steer: float, hand: float) -> void:
	var speed := absf(forward_speed)
	if speed < 5.0 or on_ground < 2:
		return
	var rate := body.angular_velocity.dot(basis.y)
	var wanted := forward_speed * tan(steer) / wheelbase
	var cap := grip * firm * GRAVITY * 0.86 / speed
	wanted = clampf(wanted, -cap, cap)
	var beyond := maxf(absf(side_slip) - peak_slip * 0.8, 0.0)
	wanted -= signf(side_slip) * minf(beyond, 0.5) * CATCH_RATE
	var help := stability * (1.0 - 0.9 * hand)
	var inertia := body.mass * (wheelbase * wheelbase + track * track) * 0.16
	body.apply_torque(basis.y * (wanted - rate) * inertia * 3.2 * help)


func _spin_free(delta: float, throttle: float) -> void:
	for wheel in wheels:
		wheel.steer = steer_angle if wheel.front else 0.0
		if wheel.driven:
			wheel.spin_speed = lerpf(wheel.spin_speed, throttle * 60.0, 0.03)
		wheel.spin = fmod(wheel.spin + wheel.spin_speed * delta, TAU)


## Ground under the first wheel that touches something.
func ground_kind() -> StringName:
	for wheel in wheels:
		if wheel.grounded:
			return wheel.ground
	return &""


## Settles all springs for the current pose, so spawning never bounces.
func reset() -> void:
	for wheel in wheels:
		wheel.press = droop
		wheel.spin_speed = -body.linear_velocity.dot(body.global_basis.z) / wheel.radius
	train.match_speed(absf(body.linear_velocity.dot(body.global_basis.z)))
