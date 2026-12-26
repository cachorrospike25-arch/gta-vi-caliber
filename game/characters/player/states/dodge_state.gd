class_name PlayerDodgeState
extends PlayerState
## A quick step or roll out of an attack. Damage is ignored for the first
## part of the move.

const SECONDS: float = 0.52
const SAFE_SECONDS: float = 0.3
const SPEED: float = 6.8

var _direction: Vector3 = Vector3.FORWARD
var _time: float = 0.0


func enter(_previous: StringName, args: Dictionary) -> void:
	_direction = args.get("direction", PlayerMotion.forward_of(player.facing))
	_time = 0.0
	player.body.set_height(PlayerTuning.CROUCH_HEIGHT)
	player.visual.play(&"roll", &"stumble")
	player.equipment.interrupt()
	Sound.play_at(&"cloth", player.global_position, -8.0)


func tick(delta: float) -> void:
	_time += delta
	var share := clampf(_time / SECONDS, 0.0, 1.0)
	var speed := lerpf(SPEED, PlayerTuning.WALK_SPEED, share * share)
	player.velocity.x = _direction.x * speed
	player.velocity.z = _direction.z * speed
	if not player.is_on_floor():
		player.velocity.y -= PlayerTuning.FALL_GRAVITY * delta
	player.turn_toward(PlayerMotion.yaw_of(_direction), 16.0, delta)
	var grounded := player.body.move_ground(delta)
	if _time < SECONDS:
		return
	player.change_state(&"ground" if grounded else &"air")


## True while attacks pass over the player.
func is_safe() -> bool:
	return _time < SAFE_SECONDS


func rig_speed() -> float:
	return SPEED * 0.6


func stance() -> StringName:
	return &"crouch"
