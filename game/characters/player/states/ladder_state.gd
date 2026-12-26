class_name PlayerLadderState
extends PlayerState
## On a ladder: up, down, off at the top, or jump away from the wall.

const GRIP_DISTANCE: float = 0.42
## Platform edge height above the feet where the climb-off starts.
const CLIMB_OFF_HEIGHT: float = 1.35
## Turning round and stepping over the edge when starting at the top.
const MOUNT_SECONDS: float = 0.5
const MOUNT_DEPTH: float = 1.0

var _ladder: Dictionary = {}
var _climb: float = 0.0
var _mount_left: float = 0.0
var _mount_from: Vector3 = Vector3.ZERO


func enter(_previous: StringName, args: Dictionary) -> void:
	_ladder = args
	player.velocity = Vector3.ZERO
	_climb = 0.0
	_mount_from = player.global_position
	_mount_left = MOUNT_SECONDS if _mount_from.y > float(_ladder["top"]) - 0.6 else 0.0
	player.body.set_height(PlayerTuning.STAND_HEIGHT)


func tick(delta: float) -> void:
	var input := player.input
	var inward: Vector3 = _ladder["inward"]
	if _mount_left > 0.0:
		_mount(inward, delta)
		return
	if input.jump_pressed or input.crouch_pressed:
		player.jump_clock.spend()
		player.velocity = -inward * 2.6
		player.change_state(&"air", {"jump": 0.45} if input.jump_pressed else {})
		return
	_climb = move_toward(_climb, -input.move.y * PlayerTuning.CLIMB_SPEED, 14.0 * delta)
	if input.sprint and _climb < 0.0:
		_climb = -PlayerTuning.CLIMB_SPEED * 2.0
	# Slide sideways onto the centre line of the ladder.
	var pull := (_grip(inward, player.global_position.y) - player.global_position) * 9.0
	player.velocity = Vector3(pull.x, _climb, pull.z)
	player.turn_toward(PlayerMotion.yaw_of(inward), 12.0, delta)
	player.body.move_free()
	if _climb > 0.0 and _climb_off(inward):
		return
	if _climb < 0.0 and (player.is_on_floor() or _below_bottom()):
		player.change_state(&"ground")
	elif player.water_depth > PlayerTuning.SWIM_ENTER_DEPTH + 0.3 and _climb < 0.0:
		player.change_state(&"swim")


func _grip(inward: Vector3, height: float) -> Vector3:
	var line: Vector3 = _ladder["line"]
	return Vector3(line.x, height, line.z) - inward * GRIP_DISTANCE


## Out over the edge first, then down: the same curve as climbing up, played
## backwards, so the body never crosses the platform.
func _mount(inward: Vector3, delta: float) -> void:
	_mount_left = maxf(_mount_left - delta, 0.0)
	var t := 1.0 - _mount_left / MOUNT_SECONDS
	var goal := _grip(inward, float(_ladder["top"]) - MOUNT_DEPTH)
	player.global_position = PlayerMotion.ledge_path(goal, _mount_from, _mount_from, 1.0 - t)
	player.velocity = Vector3.ZERO
	player.turn_toward(PlayerMotion.yaw_of(inward), 9.0, delta)


func _below_bottom() -> bool:
	return player.global_position.y < float(_ladder["bottom"]) - 0.1


## Steps onto the platform once its edge is at chest height. Above the last
## rung without a platform, the ladder simply ends.
func _climb_off(inward: Vector3) -> bool:
	var top: float = _ladder["top"]
	if player.global_position.y < top - PlayerTuning.STAND_HEIGHT:
		return false
	var ledge := LedgeProbe.find(player.body, inward, 1.2, CLIMB_OFF_HEIGHT)
	if not ledge.is_empty():
		ledge["over"] = false
		player.change_state(&"ledge", ledge)
		return true
	if player.global_position.y > top - 0.5:
		player.global_position.y = top - 0.5
		_climb = 0.0
	return false


func rig_speed() -> float:
	return _climb


func stance() -> StringName:
	return &"climb"
