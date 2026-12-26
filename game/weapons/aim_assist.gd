class_name AimAssist
extends RefCounted
## Gamepad help: the stick slows down over a target and the view follows it a
## little. Never aims by itself and never touches the mouse.

const RANGE: float = 45.0
const INNER_ANGLE: float = 1.6
const OUTER_ANGLE: float = 6.0
const STRONGEST: float = 0.42
const PULL_RATE: float = 1.1
const SCAN_SECONDS: float = 0.12

var target: Node3D = null

var _player: Player
var _timer: float = 0.0
var _angle: float = 90.0


func _init(player: Player) -> void:
	_player = player


func tick(delta: float) -> void:
	if not _player.camera.using_pad or not _player.equipment.is_aiming():
		target = null
		_angle = 90.0
		return
	_timer -= delta
	if _timer <= 0.0:
		_timer = SCAN_SECONDS
		_scan()
	if is_instance_valid(target):
		_angle = _angle_to(_chest(target))


func _scan() -> void:
	target = null
	_angle = 90.0
	for node in _player.get_tree().get_nodes_in_group("damageable"):
		var person := node as CharacterBody3D
		if person == null or person == _player or float(person.get("health")) <= 0.0:
			continue
		var chest := _chest(person)
		if chest.distance_squared_to(_player.global_position) > RANGE * RANGE:
			continue
		var angle := _angle_to(chest)
		if angle > OUTER_ANGLE or angle >= _angle:
			continue
		if not Hitscan.is_clear(_player.eye_position(), chest, _player.get_world_3d()):
			continue
		target = person
		_angle = angle


func _chest(person: Node3D) -> Vector3:
	return person.global_position + Vector3.UP * 1.25


func _angle_to(point: Vector3) -> float:
	var to_point := point - _player.camera.eye()
	return rad_to_deg(_player.camera.forward().angle_to(to_point))


## Multiplier for the stick's turn rate.
func friction() -> float:
	return friction_at(_angle, INNER_ANGLE, OUTER_ANGLE, STRONGEST)


## 1 outside the outer cone, `strongest` inside the inner one.
static func friction_at(angle: float, inner: float, outer: float, strongest: float) -> float:
	return lerpf(strongest, 1.0, smoothstep(inner, outer, angle))


## Yaw and pitch (radians) to follow the target this frame. Only while the
## player is moving something, so a resting view stays put.
func pull(delta: float) -> Vector2:
	if not is_instance_valid(target) or _angle > OUTER_ANGLE:
		return Vector2.ZERO
	var active := _player.input.wants_to_move() or absf(_player.velocity.length()) > 0.5
	if not active:
		return Vector2.ZERO
	var local := _player.camera.view_basis().inverse() * (_chest(target) - _player.camera.eye())
	var yaw_error := atan2(-local.x, -local.z)
	var pitch_error := atan2(local.y, Vector2(local.x, local.z).length())
	var share := minf(PULL_RATE * delta, 1.0)
	return Vector2(yaw_error, pitch_error) * share
