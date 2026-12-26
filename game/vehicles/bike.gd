class_name Bike
extends Vehicle
## Motorcycles and scooters: lean into turns, stay up on their own while
## ridden, stand on the kickstand when left, and throw the rider in a crash.

const LEAN_STIFFNESS: float = 110.0
const LEAN_DAMPING: float = 19.0
const STAND_LEAN: float = 0.13
## Velocity change (m/s) in a crash that throws the rider off.
const FALL_CHANGE: float = 7.0

## Lying on the ground after a fall.
var fallen: bool = false

var _lean: float = 0.0


func _make_chassis() -> Chassis:
	return BikeChassis.new()


func seat_stance(_seat: int) -> StringName:
	return &"ride"


func enter(driver: Node3D) -> void:
	fallen = false
	super(driver)


func flip_upright() -> void:
	fallen = false
	super()


func _move(delta: float, throttle: float, stop: float, steer: float, hand: float) -> bool:
	if fallen:
		return global_basis.y.y > 0.8
	var grounded := chassis.tick(delta, throttle, stop, steer, hand)
	if not grounded:
		var trim := controls.brake - controls.throttle
		apply_torque(global_basis.x * trim * inertia.x * 1.6)
		apply_torque(-global_basis.x * angular_velocity.dot(global_basis.x) * inertia.x * 1.5)
	_balance(delta, steer)
	return grounded


func _balance(delta: float, steer: float) -> void:
	var back := global_basis.z
	var tilt := asin(clampf(global_basis.x.y, -1.0, 1.0))
	var target := _lean_target(steer)
	_lean = lerpf(_lean, target, 1.0 - exp(-7.0 * delta))
	var rate := angular_velocity.dot(back)
	var push := VehicleMotion.upright_torque(tilt - _lean, rate, LEAN_STIFFNESS, LEAN_DAMPING)
	apply_torque(back * push * inertia.z)


func _lean_target(steer: float) -> float:
	if not is_controlled():
		return STAND_LEAN if linear_velocity.length() < 1.5 else 0.0
	# Mostly the turn it is in, a little of the turn asked for as a lead.
	var speed := chassis.forward_speed
	var hold := chassis.grip * chassis.firm * 9.81
	var asked := clampf(speed * absf(speed) * tan(steer) / chassis.wheelbase, -hold, hold)
	var turning := clampf(speed * angular_velocity.y, -hold, hold)
	var limit: float = spec.build.get("max_lean", 0.8)
	var lean := atan(lerpf(turning, asked, 0.3) / 9.81)
	return clampf(lean, -limit, limit) * clampf(absf(speed) / 3.0, 0.0, 1.0)


func on_crash(change: Vector3) -> void:
	if change.length() < FALL_CHANGE or not has_driver():
		return
	var motion := _last_velocity * 0.75 + Vector3.UP * 2.6
	if driven_by_player() and _driver.has_method(&"change_state"):
		var rider := _driver
		rider.call(&"change_state", &"knock", {"velocity": motion})
		rider.call(&"apply_damage", change.length() * 1.8, {"kind": &"fall", "source": self})
	elif crew != null or _driver != null:
		var person := eject_driver(null)
		if person != null and person.has_method(&"apply_damage"):
			person.call(&"apply_damage", change.length() * 2.5, {"kind": &"fall", "source": self})
	fallen = true
	apply_torque_impulse(global_basis.z * inertia.z * signf(randf() - 0.5) * 3.0)
