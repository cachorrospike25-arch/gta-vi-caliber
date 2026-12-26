class_name PlayerMotion
extends RefCounted
## Pure movement math for the player controller.
##
## Static functions only, no scene access — this is the pattern for testable
## logic (docs/ARCHITECTURE.md): the states stay thin, the math lives here and
## is covered by tests/unit/test_player_motion.gd and test_gameplay_motion.gd.


## Convert 2D input (from Input.get_vector) into a world-space direction,
## rotated so "forward" follows the camera yaw. Returns a unit vector or ZERO.
static func direction_from_input(input_dir: Vector2, camera_yaw: float) -> Vector3:
	if input_dir.is_zero_approx():
		return Vector3.ZERO
	var local := Vector3(input_dir.x, 0.0, input_dir.y)
	return local.rotated(Vector3.UP, camera_yaw).normalized()


## Target horizontal velocity for a direction and speed (y is always 0).
static func horizontal_velocity(direction: Vector3, speed: float) -> Vector3:
	return Vector3(direction.x * speed, 0.0, direction.z * speed)


## Move the current horizontal velocity toward the target, leaving y intact.
static func accelerated(
	current: Vector3, target: Vector3, acceleration: float, delta: float
) -> Vector3:
	return Vector3(
		move_toward(current.x, target.x, acceleration * delta),
		current.y,
		move_toward(current.z, target.z, acceleration * delta)
	)


## Pick this frame's acceleration rate: speeding up and braking use separate
## rates (braking is stronger, so stops feel crisp), and both are scaled by
## air_control while airborne so jumps keep their momentum.
static func acceleration_rate(
	has_input: bool, on_floor: bool, accel: float, decel: float, air_control: float
) -> float:
	var rate := accel if has_input else decel
	if not on_floor:
		rate *= air_control
	return rate


## Whether a jump should fire this frame. Combines coyote time (a late press
## shortly after walking off a ledge still counts) with jump buffering (an
## early press shortly before landing still counts). jump_spent guards
## against double-firing until the character touches the floor again.
static func should_jump(
	time_since_grounded: float,
	coyote_time: float,
	time_since_jump_pressed: float,
	buffer_time: float,
	jump_spent: bool
) -> bool:
	if jump_spent:
		return false
	return time_since_grounded <= coyote_time and time_since_jump_pressed <= buffer_time


## Velocity while latched to a ladder: forward input climbs, back input
## descends, and the world-space move direction is kept at half speed so the
## player can steer off the ladder sideways or over the top lip.
static func climb_velocity(input_dir: Vector2, direction: Vector3, climb_speed: float) -> Vector3:
	return Vector3(
		direction.x * climb_speed * 0.5, -input_dir.y * climb_speed, direction.z * climb_speed * 0.5
	)


# --- weight ------------------------------------------------------------------


## Yaw that faces a direction (front is -Z everywhere in this project).
static func yaw_of(direction: Vector3) -> float:
	return atan2(-direction.x, -direction.z)


static func forward_of(yaw: float) -> Vector3:
	return Vector3(-sin(yaw), 0.0, -cos(yaw))


## Where something is on screen: 0 = ahead, +PI/2 = right, PI = behind.
static func screen_angle(camera_yaw: float, toward: Vector3) -> float:
	var flat := Vector3(toward.x, 0.0, toward.z)
	if flat.is_zero_approx():
		return 0.0
	return -forward_of(camera_yaw).signed_angle_to(flat.normalized(), Vector3.UP)


## Push-off acceleration: strong from a standstill, fading toward full sprint.
static func push_off(speed: float, slow: float, fast: float, top_speed: float) -> float:
	return lerpf(slow, fast, clampf(speed / maxf(top_speed, 0.01), 0.0, 1.0))


## How fast the body may turn at a speed (rad/s): snappy when slow, a wide
## curve at full sprint.
static func turn_rate(speed: float, slow: float, fast: float, top_speed: float) -> float:
	var share := clampf(speed / maxf(top_speed, 0.01), 0.0, 1.0)
	return lerpf(slow, fast, share * share)


## Steers horizontal velocity with body weight. Small corrections curve at
## `turn` rad/s; reversals sharper than `pivot_angle` brake first and then
## push off the other way. y is untouched.
static func steered(
	current: Vector3,
	direction: Vector3,
	target_speed: float,
	rates: Vector2,
	turn: float,
	pivot_angle: float,
	delta: float
) -> Vector3:
	var flat := Vector3(current.x, 0.0, current.z)
	var speed := flat.length()
	if direction.is_zero_approx() or target_speed <= 0.0:
		speed = move_toward(speed, 0.0, rates.y * delta)
		var kept := flat.normalized() * speed
		return Vector3(kept.x, current.y, kept.z)
	var heading := direction
	if speed > 0.6:
		heading = flat / speed
		var angle := heading.signed_angle_to(direction, Vector3.UP)
		if absf(angle) > pivot_angle:
			speed = move_toward(speed, 0.0, rates.y * 1.15 * delta)
			return Vector3(heading.x * speed, current.y, heading.z * speed)
		heading = heading.rotated(Vector3.UP, clampf(angle, -turn * delta, turn * delta))
		# Tight corners cost a little speed, like planting a foot.
		target_speed *= 1.0 - 0.3 * clampf(absf(angle) / pivot_angle, 0.0, 1.0)
	var rate := rates.x if target_speed > speed else rates.y
	speed = move_toward(speed, target_speed, rate * delta)
	return Vector3(heading.x * speed, current.y, heading.z * speed)


# --- air ---------------------------------------------------------------------


## Launch speed that reaches `height` under `gravity`.
static func jump_speed(height: float, gravity: float) -> float:
	return sqrt(2.0 * maxf(gravity, 0.0) * maxf(height, 0.0))


## Three gravities make a jump feel weighty: floaty only while the button is
## held on the way up, heavier once released, heaviest coming down.
static func air_gravity(
	vertical_speed: float, jump_held: bool, rise: float, fall: float, cut: float
) -> float:
	if vertical_speed <= 0.0:
		return fall
	return rise if jump_held else cut


## Damage for a drop in metres: free up to `safe`, 100 at `lethal`.
static func fall_damage(drop: float, safe: float, lethal: float) -> float:
	if drop <= safe:
		return 0.0
	return pow((drop - safe) / maxf(lethal - safe, 0.01), 1.35) * 100.0


## Velocity on a slope too steep to stand on: gravity pulls along the
## surface, input only steers sideways.
static func slide_velocity(
	current: Vector3, normal: Vector3, steer: Vector3, pull: float, top_speed: float, delta: float
) -> Vector3:
	var downhill := (Vector3.DOWN - normal * Vector3.DOWN.dot(normal)).normalized()
	var sideways := downhill.cross(normal).normalized()
	var next := current - normal * current.dot(normal)
	next += downhill * pull * delta
	next += sideways * sideways.dot(steer) * pull * 0.5 * delta
	return next.limit_length(top_speed)


# --- traversal ---------------------------------------------------------------


## Smooth path over a ledge: rises first, then moves across. t is 0..1.
static func ledge_path(from: Vector3, top: Vector3, to: Vector3, t: float) -> Vector3:
	var rise := smoothstep(0.0, 0.62, t)
	var across := smoothstep(0.35, 1.0, t)
	var flat := Vector3(from.x, 0.0, from.z).lerp(Vector3(to.x, 0.0, to.z), across)
	var height := lerpf(from.y, top.y, rise)
	if t > 0.62:
		height = lerpf(top.y, to.y, smoothstep(0.62, 1.0, t))
	return Vector3(flat.x, height, flat.z)


## How long a climb takes: a hip-high wall is a hop, a tall one is work.
static func ledge_seconds(height: float) -> float:
	return clampf(0.34 + height * 0.3, 0.42, 1.05)


# --- water -------------------------------------------------------------------


## Vertical speed that settles a floating body at the waterline (a damped
## spring, so waves carry the swimmer). offset: metres below the rest height.
static func float_speed(offset: float, vertical_speed: float, delta: float) -> float:
	var pull := offset * 16.0 - vertical_speed * 6.5
	return clampf(vertical_speed + pull * delta, -3.0, 3.0)


# --- impacts -----------------------------------------------------------------


## Damage from being hit by something solid at a closing speed (m/s).
static func impact_damage(closing_speed: float, threshold: float, scale: float) -> float:
	return maxf(closing_speed - threshold, 0.0) * scale


## Launch velocity for a body hit by a vehicle: thrown along with it, a bit
## sideways off the bonnet, and up in proportion to the hit.
static func knock_velocity(vehicle_velocity: Vector3, away: Vector3) -> Vector3:
	var flat := Vector3(vehicle_velocity.x, 0.0, vehicle_velocity.z)
	var side := Vector3(away.x, 0.0, away.z).normalized()
	var push := flat * 0.82 + side * minf(flat.length() * 0.25, 3.0)
	push.y = clampf(flat.length() * 0.28, 1.2, 5.5)
	return push.limit_length(22.0)
