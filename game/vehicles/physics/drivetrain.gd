class_name Drivetrain
extends RefCounted
## Engine, automatic gearbox and air drag reduced to one force at the wheels.
## Peak power is solved from the spec, so each vehicle really reaches the
## sprint time and top speed printed in the shop.

const IDLE_RPM: float = 850.0
## Engine share of the red line that the clutch holds when pulling away.
const LAUNCH_SHARE: float = 0.30
const ROLLING: float = 0.013
const GRAVITY: float = 9.81
## Power factor of torque_curve() at the red line.
const PEAK_POWER: float = 0.84

var top_speed: float = 40.0
var mass: float = 1300.0
var power: float = 60000.0
var drag: float = 0.5
var redline: float = 6500.0
## Vehicle speed (m/s) at the red line in each forward gear.
var gear_speeds: PackedFloat32Array
var reverse_speed: float = 9.0
var shift_seconds: float = 0.28

## -1 reverse, 0 neutral, 1.. forward.
var gear: int = 1
var rpm: float = IDLE_RPM
## Counts down while the clutch is open.
var shift_left: float = 0.0
## Set for one tick after a change, for the gear sound.
var shifted: bool = false


## drive_share: part of the weight that rests on the driven wheels.
static func for_spec(spec: VehicleSpec, drive_share: float = 0.55) -> Drivetrain:
	var result := Drivetrain.new()
	result.top_speed = spec.top_speed
	result.mass = spec.mass
	result.redline = spec.build.get("redline", 6500.0)
	result.shift_seconds = spec.build.get("shift", 0.28)
	var count: int = spec.build.get("gears", 5)
	result.gear_speeds = spread_gears(count, spec.top_speed)
	if not spec.build.has("power"):
		spec.build["power"] = solve_power(result, spec, drive_share)
	result.power = spec.build["power"]
	result.drag = result.drag_for_top()
	return result


## Geometric steps from a short first gear to a last gear that just holds the
## top speed.
static func spread_gears(count: int, top: float) -> PackedFloat32Array:
	var first := clampf(top * 0.27, 6.0, 21.0)
	var last := top * 1.03
	var speeds := PackedFloat32Array()
	for i in count:
		speeds.append(first * pow(last / first, float(i) / maxf(count - 1.0, 1.0)))
	return speeds


## Torque share by engine speed share (0..1), 1 near the middle.
static func torque_curve(share: float) -> float:
	var x := clampf(share, 0.0, 1.12)
	if x > 1.0:
		return maxf(0.84 - (x - 1.0) * 8.0, 0.0)
	return 0.62 + 1.30 * x - 1.08 * x * x


## Drive force (N) at full throttle.
func force_in_gear(index: int, speed: float) -> float:
	var limit := (
		reverse_speed if index < 0 else gear_speeds[clampi(index, 1, gear_speeds.size()) - 1]
	)
	var share := maxf(absf(speed) / limit, LAUNCH_SHARE)
	return power * torque_curve(share) / (PEAK_POWER * limit)


func resistance(speed: float) -> float:
	return drag * speed * speed + ROLLING * mass * GRAVITY * minf(speed, 1.0)


## Drag coefficient that balances the engine exactly at the top speed.
func drag_for_top() -> float:
	var pull := force_in_gear(gear_speeds.size(), top_speed) - ROLLING * mass * GRAVITY
	return maxf(pull, 10.0) / (top_speed * top_speed)


## Seconds from standstill to `target` with the current power (pure maths).
func sprint(target: float, grip_force: float) -> float:
	drag = drag_for_top()
	var speed := 0.0
	var time := 0.0
	var index := 1
	const STEP := 0.04
	while speed < target and time < 60.0:
		if index < gear_speeds.size() and speed > gear_speeds[index - 1] * 0.96:
			index += 1
			time += shift_seconds
			speed -= resistance(speed) / mass * shift_seconds
		var pull := minf(force_in_gear(index, speed), grip_force)
		speed += maxf(pull - resistance(speed), 0.0) / mass * STEP
		time += STEP
	return time


## Power (W) that gives the average acceleration promised by the spec.
static func solve_power(train: Drivetrain, spec: VehicleSpec, drive_share: float) -> float:
	var target := reference_speed(spec)
	var wanted := target / spec.acceleration
	var grip_force := spec.grip * spec.mass * GRAVITY * drive_share * 0.96
	var low := spec.mass * 5.0
	var high := spec.mass * 520.0
	for i in 18:
		train.power = sqrt(low * high)
		if train.sprint(target, grip_force) > wanted:
			low = train.power
		else:
			high = train.power
	return sqrt(low * high)


## Speed used for the sprint figure: 100 km/h, less for slow vehicles.
static func reference_speed(spec: VehicleSpec) -> float:
	return minf(27.78, spec.top_speed * 0.72)


## Advances gearbox and engine speed. `throttle` 0..1, `speed` along the
## vehicle (m/s, + forward), `slip` extra wheel speed. Returns drive force (N,
## sign follows the gear).
func tick(delta: float, throttle: float, speed: float, slip: float = 0.0) -> float:
	shifted = false
	if shift_left > 0.0:
		shift_left -= delta
	var limit := reverse_speed if gear < 0 else gear_speeds[maxi(gear, 1) - 1]
	var share := (absf(speed) + slip) / limit
	var target := maxf(share, lerpf(0.0, LAUNCH_SHARE, throttle)) * redline
	if gear == 0:
		target = lerpf(IDLE_RPM, redline * 0.7, throttle)
	target = clampf(target, IDLE_RPM, redline * 1.04)
	rpm = lerpf(rpm, target, 1.0 - exp(-(9.0 if shift_left > 0.0 else 16.0) * delta))
	if gear > 0:
		_choose_gear(throttle, absf(speed), share)
	if gear == 0 or shift_left > 0.0:
		return 0.0
	var force := force_in_gear(gear, absf(speed)) * throttle
	if gear < 0 and absf(speed) > reverse_speed:
		force = 0.0
	# Lifting off: the engine holds the car back a little.
	if throttle < 0.05 and absf(speed) > 2.0:
		force = -power / maxf(limit, 6.0) * 0.045 * clampf(share, 0.0, 1.0)
	return force * (1.0 if gear > 0 else -1.0)


func _choose_gear(throttle: float, speed: float, share: float) -> void:
	if shift_left > 0.0:
		return
	var up_at := lerpf(0.42, 0.965, clampf(throttle, 0.0, 1.0))
	if gear < gear_speeds.size() and share > up_at:
		_shift(gear + 1)
		return
	if gear > 1:
		# Stay out of a lower gear until it would sit well below the shift point.
		var below := speed / gear_speeds[gear - 2]
		var down_at := lerpf(0.30, 0.80, clampf(throttle, 0.0, 1.0))
		if below < down_at:
			_shift(gear - 1)


func _shift(to: int) -> void:
	gear = to
	shift_left = shift_seconds
	shifted = true


## Puts the box in the right gear at once (spawned at speed, leaving neutral).
func match_speed(speed: float) -> void:
	gear = 1
	while gear < gear_speeds.size() and speed > gear_speeds[gear - 1] * 0.6:
		gear += 1
	rpm = clampf(speed / gear_speeds[gear - 1] * redline, IDLE_RPM, redline)


func gear_label() -> String:
	return "R" if gear < 0 else ("N" if gear == 0 else str(gear))


func rpm_ratio() -> float:
	return clampf(rpm / redline, 0.0, 1.0)
