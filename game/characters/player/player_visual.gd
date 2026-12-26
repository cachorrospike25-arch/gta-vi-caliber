class_name PlayerVisual
extends Node3D
## The body everyone sees: owns the CharacterRig, smooths physics ticks and
## stair steps into fluid motion, and turns state into pose. Talks to the rig
## only through its documented API.

const FOOT_SPACING_WALK: float = 0.72
const FOOT_SPACING_SPRINT: float = 1.65

var rig: CharacterRig = null

var _player: Player
var _from: Vector3 = Vector3.ZERO
var _to: Vector3 = Vector3.ZERO
var _yaw_from: float = 0.0
var _yaw_to: float = 0.0
var _seated: bool = false
var _seat_stance: StringName = &"stand"
var _turn: float = 0.0
var _lean: float = 0.0
var _step_left: float = 0.4
var _held: Node3D = null
var _shadow_only: bool = false


func setup(player: Player) -> void:
	_player = player
	top_level = true
	process_priority = 5
	jump_to_body()


func rebuild(profile: CharacterProfile) -> void:
	if rig != null:
		rig.apply_profile(profile)
		return
	rig = CharacterFactory.create(profile)
	add_child(rig)
	if _held != null:
		rig.hold(_held)
	if rig.has_method(&"set_is_player"):
		rig.call(&"set_is_player", true)


## Forgets interpolation history (teleports, seats).
func jump_to_body() -> void:
	_from = _player.global_position if _player.is_inside_tree() else _player.position
	_to = _from
	_yaw_from = _player.facing
	_yaw_to = _yaw_from
	if is_inside_tree():
		global_transform = Transform3D(Basis(Vector3.UP, _yaw_to), _to)


## Records the tick that just ended. Called by Player after the state moved.
func after_tick(delta: float) -> void:
	_from = _to
	_to = _player.global_position
	_yaw_from = _yaw_to
	_yaw_to = _player.facing
	_turn = lerpf(_turn, angle_difference(_yaw_from, _yaw_to) / delta, 0.25)
	if _from.distance_squared_to(_to) > 9.0:
		_from = _to
	_footsteps(delta)


## Feet position between ticks, with stair steps smoothed out.
func smooth_position() -> Vector3:
	if _seated:
		return global_position
	return _from.lerp(_to, Engine.get_physics_interpolation_fraction())


func _process(delta: float) -> void:
	if rig == null or _player == null:
		return
	var stance := _player.state.stance()
	if _seated:
		stance = _seat_stance
	else:
		var share := Engine.get_physics_interpolation_fraction()
		var yaw := lerp_angle(_yaw_from, _yaw_to, share)
		var at := _from.lerp(_to, share) + Vector3.UP * _player.body.settle_step(delta)
		global_transform = Transform3D(Basis(Vector3.UP, yaw), at)
	var speed := 0.0 if _seated else _player.state.rig_speed()
	rig.set_locomotion(speed, stance, _turn)
	var wanted := clampf(-_turn * speed * 0.009, -0.16, 0.16) if stance == &"stand" else 0.0
	_lean = CameraFeel.exp_smoothed(_lean, wanted, 7.0, delta)
	rig.rotation.z = _lean


# --- seats -------------------------------------------------------------------


## Places the body in a vehicle seat (global transform, hips on the cushion).
func sit_at(seat: Transform3D, stance: StringName) -> void:
	_seated = true
	_seat_stance = stance
	visible = true
	global_transform = seat.orthonormalized()


func hide_in_vehicle() -> void:
	_seated = true
	visible = false


func leave_seat() -> void:
	_seated = false
	visible = true
	jump_to_body()


# --- actions -----------------------------------------------------------------


## Plays a one-shot. `fallback` covers rigs that do not know the action.
func play(action: StringName, fallback: StringName = &"") -> void:
	if rig == null:
		return
	var chosen := action
	if fallback != &"" and rig.has_method(&"has_action") and not rig.call(&"has_action", action):
		chosen = fallback
	elif fallback != &"" and not rig.has_method(&"has_action"):
		chosen = fallback
	rig.play_action(chosen)


func stop() -> void:
	if rig != null:
		rig.stop_action()


func aim(weight: float, pitch: float, grip: StringName) -> void:
	if rig != null:
		rig.set_aim(weight, pitch, grip)


func hold(item: Node3D) -> void:
	_held = item
	if rig != null:
		rig.hold(item)


func express(mood: StringName, weight: float = 1.0) -> void:
	if rig != null:
		rig.set_expression(mood, weight)


## First person: the body keeps its shadow but leaves the view.
func set_shadow_only(enabled: bool) -> void:
	if enabled == _shadow_only or rig == null:
		return
	_shadow_only = enabled
	var mode := (
		GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		if enabled
		else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	)
	for node in rig.find_children("*", "GeometryInstance3D", true, false):
		(node as GeometryInstance3D).cast_shadow = mode


# --- feet --------------------------------------------------------------------


## One sound per stride; the stride gets longer with speed.
func _footsteps(delta: float) -> void:
	var stance := _player.state.stance()
	if stance != &"stand" and stance != &"crouch" or not _player.is_on_floor():
		_step_left = 0.25
		return
	var speed := Vector2(_player.velocity.x, _player.velocity.z).length()
	if speed < 0.5:
		return
	_step_left -= speed * delta
	if _step_left > 0.0:
		return
	var pace := clampf(speed / PlayerTuning.SPRINT_SPEED, 0.0, 1.0)
	_step_left = lerpf(FOOT_SPACING_WALK, FOOT_SPACING_SPRINT, pace)
	var loudness := lerpf(0.35, 1.0, pace) * (0.35 if stance == &"crouch" else 1.0)
	_step_sound(loudness, pace)


func _step_sound(loudness: float, pace: float) -> void:
	var at := _player.global_position
	if _player.water_depth > 0.05:
		Sound.play_at(&"step_water", at, linear_to_db(loudness))
		CombatFx.splash(at + Vector3.UP * _player.water_depth, 0.25 * pace)
		return
	if not Sound.has_method(&"footstep"):
		return
	var ground: Object = null
	var contact := _player.get_last_slide_collision()
	if contact != null:
		ground = contact.get_collider()
	var surface: StringName = Sound.call(&"surface_at", at, ground)
	Sound.call(&"footstep", surface, at, loudness)
	if pace > 0.85 and surface in [&"sand", &"dirt"]:
		CombatFx.dust(at, 0.25)
