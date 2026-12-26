class_name WeaponMath
extends RefCounted
## Pure combat arithmetic: falloff, cones, bloom, arcs, melee reach.
## Covered by tests/unit/test_gameplay_combat.gd.

const CRITICAL_SCALE: float = 1.6
## Vehicles shrug most of it off.
const VEHICLE_SCALE: float = 0.4
const THROW_GRAVITY: float = 14.0


## Share of the damage left at a distance: full until x, falling to `least`
## at y and staying there.
static func falloff(distance: float, full_until: float, minimum_from: float, least: float) -> float:
	if minimum_from <= full_until:
		return 1.0 if distance <= full_until else least
	return lerpf(1.0, least, smoothstep(full_until, minimum_from, distance))


## Damage of one hit from the table of a piece of equipment.
static func damage_at(data: Dictionary, base: float, distance: float) -> float:
	var span: Vector2 = data.get("falloff", Vector2(1000.0, 1000.0))
	return base * falloff(distance, span.x, span.y, data.get("least", 1.0))


## Direction inside a cone. `a` and `b` are random numbers 0..1; the square
## root spreads shots evenly over the disc.
static func in_cone(direction: Vector3, half_angle: float, a: float, b: float) -> Vector3:
	if half_angle <= 0.0:
		return direction.normalized()
	var ahead := direction.normalized()
	var helper := Vector3.UP if absf(ahead.y) < 0.95 else Vector3.RIGHT
	var right := ahead.cross(helper).normalized()
	var up := right.cross(ahead)
	var radius := tan(deg_to_rad(half_angle)) * sqrt(a)
	return (ahead + (right * cos(b * TAU) + up * sin(b * TAU)) * radius).normalized()


static func bloom_after_shot(bloom: float, per_shot: float, limit: float) -> float:
	return minf(bloom + per_shot, limit)


## Bloom shrinks fast at first, then settles.
static func bloom_recovered(bloom: float, delta: float) -> float:
	return maxf(bloom - (bloom * 3.2 + 0.8) * delta, 0.0)


## Current cone: stance, movement and recent shots added together.
static func cone(base: float, bloom: float, speed: float, crouched: bool, airborne: bool) -> float:
	var angle := base + bloom + clampf(speed, 0.0, 8.0) * 0.18
	if crouched:
		angle *= 0.72
	return angle + (3.5 if airborne else 0.0)


## Hits in the top fifth of a standing body count as critical.
static func is_critical(hit_height: float, body_height: float) -> bool:
	return hit_height >= body_height * 0.82


# --- thrown things -----------------------------------------------------------


## Launch velocity for an aim direction; a little lift makes flat throws arc.
static func throw_velocity(direction: Vector3, speed: float) -> Vector3:
	return (direction.normalized() + Vector3.UP * 0.22).normalized() * speed


static func arc_position(from: Vector3, velocity: Vector3, time: float) -> Vector3:
	return from + velocity * time + Vector3.DOWN * THROW_GRAVITY * 0.5 * time * time


## Points of a flight path for the preview.
static func arc_points(
	from: Vector3, velocity: Vector3, step: float, count: int
) -> PackedVector3Array:
	var points := PackedVector3Array()
	for index in count:
		points.append(arc_position(from, velocity, step * float(index)))
	return points


## Velocity after bouncing off a surface.
static func bounced(velocity: Vector3, normal: Vector3, bounce: float) -> Vector3:
	var into := normal * velocity.dot(normal)
	return (velocity - into) * 0.72 - into * bounce


# --- melee -------------------------------------------------------------------


## Is a target inside a swing? reach counts to its surface, arc is the full
## opening in degrees.
static func in_swing(
	forward: Vector3, to_target: Vector3, reach: float, arc: float, target_radius: float
) -> bool:
	if absf(to_target.y) > 1.6:
		return false
	var flat := Vector3(to_target.x, 0.0, to_target.z)
	var distance := flat.length()
	if distance - target_radius > reach:
		return false
	if distance < target_radius + 0.25:
		return true
	return rad_to_deg(forward.angle_to(flat)) <= arc * 0.5


## Does a guard cover this attack? Only the front 140 degrees.
static func is_guarded(facing: Vector3, attack_direction: Vector3) -> bool:
	var flat := Vector3(attack_direction.x, 0.0, attack_direction.z)
	if flat.is_zero_approx():
		return false
	return facing.dot(-flat.normalized()) > cos(deg_to_rad(70.0))
