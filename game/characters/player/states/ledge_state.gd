class_name PlayerLedgeState
extends PlayerState
## Vaulting over low obstacles and climbing onto higher ones, along a path
## computed by LedgeProbe. Collision is ignored during the move because the
## landing spot was already proven free.

var _from: Vector3
var _top: Vector3
var _land: Vector3
var _inward: Vector3
var _over: bool = false
var _crouch: bool = false
var _duration: float = 0.5
var _time: float = 0.0
var _exit_speed: float = 0.0


func enter(_previous: StringName, args: Dictionary) -> void:
	_from = player.global_position
	_top = args["top"] + Vector3.UP * 0.04
	_land = args["land"]
	_inward = args["inward"]
	_over = args["over"]
	_crouch = args.get("crouch", false)
	_time = 0.0
	var height: float = args["height"]
	_duration = PlayerMotion.ledge_seconds(height) * (0.92 if _over else 1.0)
	var flat := Vector2(player.velocity.x, player.velocity.z).length()
	_exit_speed = minf(flat, 5.5) if _over else 0.8
	player.velocity = Vector3.ZERO
	player.body.set_height(PlayerTuning.CROUCH_HEIGHT)
	player.vitals.spend(PlayerTuning.JUMP_COST)
	var action := &"vault" if _over else &"climb_up"
	player.visual.play(action, &"jump")
	Sound.play_at(&"cloth", player.global_position, -10.0)


func tick(delta: float) -> void:
	_time += delta
	var t := clampf(_time / _duration, 0.0, 1.0)
	player.global_position = PlayerMotion.ledge_path(_from, _top, _land, t)
	player.turn_toward(PlayerMotion.yaw_of(_inward), 14.0, delta)
	if t < 1.0:
		return
	player.velocity = _inward * _exit_speed
	player.change_state(&"ground", {"crouch": _crouch})


func rig_speed() -> float:
	return PlayerTuning.JOG_SPEED if _over else 1.2


func stance() -> StringName:
	return &"air" if _over else &"climb"


func camera_mode() -> StringName:
	return &"normal"
