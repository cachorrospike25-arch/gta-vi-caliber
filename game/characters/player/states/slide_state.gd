class_name PlayerSlideState
extends PlayerState
## Sliding down a slope too steep to stand on.

const LEAVE_AFTER: float = 0.12
const HURT_SPEED: float = 11.0

var _normal: Vector3 = Vector3.UP
var _lost: float = 0.0
var _start_y: float = 0.0


## True while the body leans on ground steeper than it can stand on.
static func is_steep(body: Player) -> bool:
	if body.is_on_floor() or not body.is_on_wall():
		return false
	var tilt := body.get_wall_normal().y
	return tilt > 0.2 and tilt <= cos(PlayerTuning.FLOOR_ANGLE)


func enter(_previous: StringName, _args: Dictionary) -> void:
	_normal = player.get_wall_normal()
	_lost = 0.0
	_start_y = player.global_position.y
	player.body.set_height(PlayerTuning.STAND_HEIGHT)


func tick(delta: float) -> void:
	var steer := PlayerMotion.direction_from_input(player.input.move, player.camera.yaw)
	player.velocity = PlayerMotion.slide_velocity(
		player.velocity,
		_normal,
		steer,
		PlayerTuning.SLIDE_ACCEL,
		PlayerTuning.SLIDE_MAX_SPEED,
		delta
	)
	# Press into the slope so contact is kept over bumps.
	player.velocity -= _normal * 2.0
	player.body.move_free()
	if player.velocity.length() > 1.0:
		player.turn_toward(PlayerMotion.yaw_of(player.velocity), 6.0, delta)
	if player.jump_clock.pressed_recently():
		player.jump_clock.spend()
		player.velocity += _normal * 3.0
		player.change_state(&"air", {"jump": 0.7})
		return
	if player.water_depth > PlayerTuning.SWIM_ENTER_DEPTH:
		player.change_state(&"swim")
	elif player.is_on_floor():
		_arrive()
	elif is_steep(player):
		_normal = player.get_wall_normal()
		_lost = 0.0
	else:
		_lost += delta
		if _lost > LEAVE_AFTER:
			player.change_state(&"air")


func _arrive() -> void:
	var speed := player.velocity.length()
	if speed > HURT_SPEED:
		player.apply_damage((speed - HURT_SPEED) * 6.0, {"kind": &"fall"})
	if player.health > 0.0:
		player.change_state(&"ground", {"slow": 0.25})


func rig_speed() -> float:
	return 0.0


func stance() -> StringName:
	return &"crouch"


func camera_mode() -> StringName:
	return &"air"
