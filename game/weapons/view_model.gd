class_name ViewModel
extends Node3D
## The item in hand as the player sees it in first person: a copy in front
## of the eye with sway, walking bob, kick, reload dip and swing. Drawn small
## and close, so it stays out of walls.

const HAND_MODEL: String = "res://weapons/models/hand.glb"
const SIZE: float = 0.42
const HIP: Dictionary = {
	&"one_hand": Vector3(0.2, -0.2, -0.5),
	&"two_hand": Vector3(0.17, -0.22, -0.4),
	&"melee": Vector3(0.26, -0.24, -0.5),
}
const AIMED: Vector3 = Vector3(0.03, -0.14, -0.4)
const SWAY: float = 0.03
const SWAY_LIMIT: float = 0.05

var _player: Player
var _held: HeldItem = null
var _grip: StringName = &"one_hand"
var _aim: float = 0.0
var _kick: float = 0.0
var _bob: float = 0.0
var _sway: Vector2 = Vector2.ZERO
var _last_view: Vector2 = Vector2.ZERO


func setup(player: Player) -> void:
	_player = player
	name = "ViewModel"
	visible = false
	scale = Vector3.ONE * SIZE
	process_priority = 30
	player.camera.camera_node().add_child(self)


func show_item(item: ItemDef) -> void:
	if _held != null:
		_held.queue_free()
		_held = null
	if item == null:
		return
	_grip = item.data.get("grip", &"one_hand")
	_held = HeldItem.new(item)
	if ResourceLoader.exists(HAND_MODEL):
		_held.add_child((load(HAND_MODEL) as PackedScene).instantiate())
	add_child(_held)
	for mesh: MeshInstance3D in _held.find_children("*", "MeshInstance3D", true, false):
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## 0 = put away, 1 = in position; same value as the item in the hand.
func pose(ready: float) -> void:
	if _held != null:
		_held.pose(ready)


func kick(strength: float) -> void:
	_kick = minf(_kick + strength * 0.03, 0.12)


func is_showing() -> bool:
	return visible and _held != null


func muzzle_position() -> Vector3:
	return _held.muzzle_position()


func _process(delta: float) -> void:
	var hands := _player.equipment
	visible = _held != null and _player.camera.is_first_person() and not hands.stowed
	if not visible:
		return
	_aim = CameraFeel.exp_smoothed(_aim, 1.0 if hands.is_aiming() else 0.0, 14.0, delta)
	_kick = CameraFeel.exp_smoothed(_kick, 0.0, 12.0, delta)
	_follow_view(delta)
	var speed := Vector2(_player.velocity.x, _player.velocity.z).length()
	_bob += speed * delta * 1.9
	var walk := clampf(speed / 5.0, 0.0, 1.2) * (1.0 - _aim * 0.85) * float(_player.is_on_floor())
	var rest: Vector3 = (HIP.get(_grip, HIP[&"one_hand"]) as Vector3).lerp(AIMED, _aim)
	rest += Vector3(sin(_bob) * 0.012, -absf(cos(_bob)) * 0.014, 0.0) * walk
	rest += Vector3(_sway.x, _sway.y, _kick)
	var turned := Vector3(_kick * 1.6 + _sway.y, _sway.x * 1.5, 0.0)
	if hands.is_reloading():
		var dip := sin(clampf(hands.reload_ratio(), 0.0, 1.0) * PI)
		rest.y -= dip * 0.12
		turned += Vector3(-0.5, 0.0, 0.5) * dip
	turned += _swing(hands.swing())
	position = rest * Vector3(_player.camera.shoulder, 1.0, 1.0)
	rotation = turned


## The item trails a little behind the view when it turns.
func _follow_view(delta: float) -> void:
	var view := Vector2(_player.camera.yaw, _player.camera.pitch)
	var turned := Vector2(angle_difference(_last_view.x, view.x), view.y - _last_view.y)
	_last_view = view
	var wanted := (turned / maxf(delta, 0.001) * SWAY * 0.2).limit_length(SWAY_LIMIT)
	_sway = _sway.lerp(wanted, 1.0 - exp(-10.0 * delta))


## Turn of the item during a strike; progress 0..1, below 0 when idle.
static func _swing(progress: float) -> Vector3:
	if progress < 0.0 or progress >= 1.0:
		return Vector3.ZERO
	var back := smoothstep(0.0, 0.22, progress) * (1.0 - smoothstep(0.22, 0.42, progress))
	var through := smoothstep(0.22, 0.45, progress) * (1.0 - smoothstep(0.6, 1.0, progress))
	return Vector3(0.7, -0.5, 0.0) * back + Vector3(-0.9, 1.0, 0.7) * through
