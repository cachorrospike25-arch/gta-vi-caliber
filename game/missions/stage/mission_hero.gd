class_name MissionHero
extends RefCounted
## The player as missions, events and police see them. Without a player in
## the tree (unit tests) it is a point that the simulator moves around, so
## the same mission logic runs everywhere.

static var virtual_position: Vector3 = Vector3.ZERO
static var virtual_speed: float = 0.0
static var virtual_vehicle: MissionVehicle = null


static func is_real() -> bool:
	return is_instance_valid(Game.player) and Game.player.is_inside_tree()


static func reset_virtual(position_value: Vector3 = Vector3.ZERO) -> void:
	virtual_position = position_value
	virtual_speed = 0.0
	virtual_vehicle = null


static func position() -> Vector3:
	if is_real():
		var car := vehicle_node()
		return car.global_position if car != null else Game.player.global_position
	return virtual_vehicle.position if virtual_vehicle != null else virtual_position


static func vehicle_node() -> Vehicle:
	if not is_real():
		return null
	return Game.player.vehicle if is_instance_valid(Game.player.vehicle) else null


## True when the player sits in this mission vehicle.
static func rides(car: MissionVehicle) -> bool:
	if car == null:
		return false
	if is_real():
		return car.node != null and car.node == vehicle_node()
	return virtual_vehicle == car


static func is_driving() -> bool:
	return vehicle_node() != null if is_real() else virtual_vehicle != null


static func speed() -> float:
	if not is_real():
		return virtual_speed
	var car := vehicle_node()
	return car.linear_velocity.length() if car != null else Game.player.velocity.length()


## Direction the body (or vehicle) points to, flat.
static func facing() -> Vector3:
	if not is_real():
		return Vector3.FORWARD
	var car := vehicle_node()
	var basis := car.global_basis if car != null else Game.player.global_basis
	var forward := -basis.z
	return Vector3(forward.x, 0.0, forward.z).normalized()


static func is_down() -> bool:
	return is_real() and Game.player.health <= 0.0


static func is_crouching() -> bool:
	if not is_real():
		return true
	var stance: Variant = Game.player.get("stance")
	if stance != null:
		return StringName(str(stance)) == &"crouch"
	return Input.is_action_pressed("crouch")


## Moves the player at once. The caller makes sure the ground is loaded
## (MissionStage.relocate does it for long jumps).
static func put(destination: Vector3, yaw: float = 0.0) -> void:
	if not is_real():
		if virtual_vehicle != null:
			virtual_vehicle.position = destination
		virtual_position = destination
		return
	var car := vehicle_node()
	if car == null:
		Game.player.teleport(destination, yaw)
		return
	car.linear_velocity = Vector3.ZERO
	car.angular_velocity = Vector3.ZERO
	car.global_transform = Transform3D(Basis(Vector3.UP, yaw), destination + Vector3.UP * 0.6)
	Game.player.global_position = destination


static func board(car: MissionVehicle) -> void:
	if not is_real():
		virtual_vehicle = car
		virtual_position = car.position
	elif car.node is Vehicle and vehicle_node() != car.node:
		step_out()
		Game.player.enter_vehicle(car.node)


static func step_out() -> void:
	if not is_real():
		if virtual_vehicle != null:
			virtual_position = virtual_vehicle.position + Vector3(2.0, 0.0, 0.0)
		virtual_vehicle = null
	elif vehicle_node() != null:
		Game.player.leave_vehicle()


static func hurt(amount: float, kind: StringName, source: Node3D = null) -> void:
	if is_real():
		var info := {"kind": kind, "source": source, "position": position()}
		Game.player.apply_damage(amount, info)
