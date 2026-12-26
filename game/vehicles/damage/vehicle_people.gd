class_name VehiclePeople
extends RefCounted
## People hit by a vehicle. Bodies of people are kinematic, so contact is
## found by geometry before the physics engine sees it. The player looks
## after itself (gameplay: VehicleImpact); this handles everyone else.

const HURT_SPEED: float = 2.4
const REPEAT_SECONDS: float = 1.4

var vehicle: Vehicle

var _near: Array[Node3D] = []
var _until: Dictionary = {}


func _init(owner: Vehicle) -> void:
	vehicle = owner


## Collects candidates a few times per second.
func scan() -> void:
	_near.clear()
	var speed := vehicle.linear_velocity.length()
	if speed < 1.0 or not vehicle.is_inside_tree():
		return
	var reach := vehicle.spec.size.z * 0.6 + 2.0 + speed * 0.5
	var here := vehicle.global_position
	for node in vehicle.get_tree().get_nodes_in_group("npcs"):
		var person := node as Node3D
		if person != null and person.global_position.distance_squared_to(here) < reach * reach:
			_near.append(person)


func tick() -> void:
	if _near.is_empty():
		return
	var now := Time.get_ticks_msec() * 0.001
	for person: Variant in _near:
		if is_instance_valid(person) and float(_until.get(person, 0.0)) < now:
			_check(person, now)


func _check(person: Node3D, now: float) -> void:
	var closing := strike_speed(
		vehicle.global_transform, vehicle.linear_velocity, vehicle.spec.size, person.global_position
	)
	if closing < 0.6 or vehicle.seats.passengers.values().has(person):
		return
	_until[person] = now + REPEAT_SECONDS
	if closing < HURT_SPEED:
		return
	var way := vehicle.linear_velocity.normalized()
	var driver: Node3D = vehicle.get_driver()
	var info := {
		"source": driver if driver != null else vehicle,
		"kind": &"vehicle",
		"direction": way,
		"position": person.global_position + Vector3.UP * 0.8,
		"speed": closing,
	}
	if person.has_method(&"apply_damage"):
		person.call(&"apply_damage", damage_for(closing), info)
	Sound.play_at(&"impact_body", person.global_position, clampf(closing - 9.0, -8.0, 3.0))
	Events.danger_raised.emit(person.global_position, 20.0, 0.6)
	if vehicle.driven_by_player():
		var severity := 1 if closing < 5.0 else (2 if closing < 11.0 else 3)
		Events.crime_committed.emit(&"collision", person.global_position, severity, driver)


## Speed (m/s) of the bodywork toward a person standing at `feet`, or 0 when
## out of touch.
static func strike_speed(at: Transform3D, motion: Vector3, size: Vector3, feet: Vector3) -> float:
	var local := at.affine_inverse() * (feet + Vector3.UP * 0.7)
	if local.y < 0.0 or local.y > size.y + 0.35:
		return 0.0
	var half := Vector3(size.x * 0.5, 0.0, size.z * 0.5)
	var nearest := Vector3(
		clampf(local.x, -half.x, half.x), local.y, clampf(local.z, -half.z, half.z)
	)
	var away := local - nearest
	if away.length() > 0.42:
		return 0.0
	var way := (at.basis * away).normalized() if away.length() > 0.02 else motion.normalized()
	return maxf(motion.dot(way), 0.0)


static func damage_for(speed: float) -> float:
	return clampf((speed - HURT_SPEED) * 7.5, 0.0, 160.0)
