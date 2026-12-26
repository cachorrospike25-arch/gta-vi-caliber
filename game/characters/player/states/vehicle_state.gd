class_name PlayerVehicleState
extends PlayerState
## Walks to the door, deals with locks and drivers, gets in, sits, gets out.
## args: vehicle, seat, instant (no walking, no door animation).

const APPROACH_SPEED: float = 3.4
const APPROACH_TIMEOUT: float = 2.6
const ARRIVE_RADIUS: float = 0.45
const ENTER_SECONDS: float = 0.95
## Share of the door animation after which the wheel is taken over.
const HAND_OVER: float = 0.55
const PICK_SECONDS: float = 3.0
const FORCE_SECONDS: float = 1.1

var _car: Vehicle = null
var _seat: int = 0
var _phase: StringName = &"seated"
var _time: float = 0.0
var _from: Transform3D
var _was_locked: bool = false
var _was_occupied: bool = false


func enter(_previous: StringName, args: Dictionary) -> void:
	_car = args["vehicle"]
	_seat = args.get("seat", 0)
	_time = 0.0
	player.equipment.holster()
	_was_locked = player.vehicles.is_locked(_car)
	_was_occupied = player.vehicles.is_occupied(_car)
	if args.get("instant", false):
		_sit()
		return
	var door := player.vehicles.door_position(_car, _seat)
	_phase = &"approach" if door != Vector3.INF else &"door"
	if _phase == &"door":
		_start_door()


func exit(_next: StringName) -> void:
	player.visual.leave_seat()
	if player.vehicles.current != null:
		player.vehicles.release()
	_car = null


func tick(delta: float) -> void:
	_time += delta
	if not is_instance_valid(_car):
		player.vehicles.current = null
		player.change_state(&"ground")
		return
	match _phase:
		&"approach":
			_approach(delta)
		&"unlock":
			_unlock(delta)
		&"door":
			_open_door()
		&"seated":
			_ride()


## Straight walk to the door handle; gives up when the car drives off.
func _approach(delta: float) -> void:
	var door := player.vehicles.door_position(_car, _seat)
	var offset := door - player.global_position
	offset.y = 0.0
	var gone := _car.linear_velocity.length() > 6.0 or offset.length() > 7.0
	if gone or player.input.jump_pressed or player.input.vehicle_pressed:
		player.input.vehicle_pressed = false
		player.change_state(&"ground")
		return
	if offset.length() < ARRIVE_RADIUS or _time > APPROACH_TIMEOUT:
		_start_door()
		return
	var direction := offset.normalized()
	player.velocity = PlayerMotion.accelerated(
		player.velocity, direction * APPROACH_SPEED, PlayerTuning.ACCEL_SLOW, delta
	)
	player.velocity.y = 0.0 if player.is_on_floor() else player.velocity.y - 19.0 * delta
	player.turn_toward(PlayerMotion.yaw_of(direction), 12.0, delta)
	player.body.move_ground(delta)


func _start_door() -> void:
	_time = 0.0
	player.velocity = Vector3.ZERO
	_face_car()
	if _was_locked and not _was_occupied:
		_phase = &"unlock"
		player.visual.play(&"interact")
		return
	_phase = &"door"
	_from = Transform3D(Basis(Vector3.UP, player.facing), player.global_position)
	player.visual.play(&"enter_vehicle")
	Sound.play_at(&"door_open", _car.global_position, -4.0)
	if _was_occupied:
		player.vehicles.eject_driver(_car)


func _face_car() -> void:
	var to_car := _car.global_position - player.global_position
	to_car.y = 0.0
	if to_car.length() > 0.2:
		player.facing = PlayerMotion.yaw_of(to_car.normalized())


## A lock pick is quiet; without one the door is forced, which is not.
func _unlock(_delta: float) -> void:
	var quiet := Inventory.has(&"lockpick")
	var needed := PICK_SECONDS if quiet else FORCE_SECONDS
	if player.input.wants_to_move() and _time > 0.25:
		player.action_progress = 0.0
		player.change_state(&"ground")
		return
	player.action_progress = clampf(_time / needed, 0.0, 1.0)
	if _time < needed:
		return
	player.action_progress = 0.0
	if quiet:
		Inventory.wear_lockpick()
		Sound.play_at(&"lock_beep", _car.global_position, -8.0)
	else:
		Sound.play_at(&"glass_break", _car.global_position)
		_car.apply_damage(4.0, {"source": player, "kind": &"melee"})
		Events.crime_committed.emit(&"vandalism", _car.global_position, 1, player)
		Events.danger_raised.emit(_car.global_position, 18.0, 0.4)
	player.vehicles.unlock(_car)
	_was_locked = not quiet
	_phase = &"door"
	_time = 0.0
	_from = Transform3D(Basis(Vector3.UP, player.facing), player.global_position)
	player.visual.play(&"enter_vehicle")


## The wheel changes hands midway; the body keeps sliding onto the seat.
func _open_door() -> void:
	var t := _time / ENTER_SECONDS
	if player.vehicles.has_seat(_car):
		var slide := smoothstep(HAND_OVER * 0.7, 1.0, t)
		var goal := player.vehicles.seat_transform(_car, _seat)
		player.visual.sit_at(_from.interpolate_with(goal, slide), &"stand")
	elif t < 1.0 and player.vehicles.current == null and t > 0.35:
		_sit()
		return
	if t >= HAND_OVER and player.vehicles.current == null:
		_sit()
		_phase = &"door"
	if t >= 1.0:
		_phase = &"seated"
		Sound.play_at(&"door_close", _car.global_position, -4.0)


func _sit() -> void:
	player.vehicles.report_theft(_car, _was_occupied, _was_locked)
	player.vehicles.take(_car, _seat)
	_phase = &"seated"


func _ride() -> void:
	player.global_position = _car.global_position
	player.facing = _car.global_rotation.y
	player.velocity = _car.linear_velocity
	if player.vehicles.has_seat(_car):
		player.visual.sit_at(player.vehicles.seat_transform(_car, _seat), _seat_stance())
	else:
		player.visual.hide_in_vehicle()
	if player.input.vehicle_pressed:
		# Consumed: the same press must not open the door again.
		player.input.vehicle_pressed = false
		step_out()


func _seat_stance() -> StringName:
	if not is_instance_valid(_car):
		return &"stand"
	if _car.has_method(&"seat_stance"):
		return _car.call(&"seat_stance", _seat)
	var category: StringName = _car.spec.category if _car.spec != null else &"sedan"
	if String(category).begins_with("moto"):
		return &"ride"
	return &"drive" if _seat == 0 else &"sit"


## Stepping out of a moving vehicle is a tumble, and it hurts.
func step_out() -> void:
	var motion := _car.linear_velocity
	if motion.length() > 1.0:
		player.impacts.ignore(_car)
	player.vehicles.release()
	var speed := motion.length()
	if speed < PlayerTuning.TUMBLE_SPEED:
		player.velocity = motion
		player.visual.play(&"exit_vehicle")
		player.change_state(&"ground")
		return
	var hurt := PlayerMotion.impact_damage(speed, PlayerTuning.TUMBLE_SPEED, 2.2)
	player.change_state(&"knock", {"velocity": motion * 0.85 + Vector3.UP * 1.5})
	player.apply_damage(hurt, {"kind": &"fall"})


func stance() -> StringName:
	return &"stand" if _phase != &"seated" else _seat_stance()


func camera_mode() -> StringName:
	return &"normal"
