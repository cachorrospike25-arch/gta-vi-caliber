class_name OrbitCamera
extends Node3D
## The camera on foot: over the shoulder, first person, and through lenses.
##
## It floats free of the body (top_level) and follows its smoothed position.
## Modes are data; everything blends. Vehicles bring their own cameras and
## this one resumes through make_current().

## side/height/distance in metres, fov is added to the user's setting, lag is
## how fast the pivot catches up (higher = stiffer).
const MODES: Dictionary = {
	&"normal": {"distance": 3.3, "side": 0.42, "height": 1.54, "fov": 0.0, "lag": 16.0},
	&"sprint": {"distance": 3.8, "side": 0.34, "height": 1.5, "fov": 8.0, "lag": 11.0},
	&"crouch": {"distance": 2.8, "side": 0.48, "height": 1.08, "fov": -1.0, "lag": 16.0},
	&"aim": {"distance": 1.5, "side": 0.5, "height": 1.56, "fov": 0.0, "lag": 60.0},
	&"aim_low": {"distance": 1.45, "side": 0.5, "height": 1.06, "fov": 0.0, "lag": 60.0},
	&"air": {"distance": 3.8, "side": 0.36, "height": 1.5, "fov": 3.0, "lag": 12.0},
	&"swim": {"distance": 4.0, "side": 0.2, "height": 1.62, "fov": 0.0, "lag": 8.0},
	&"dive": {"distance": 3.6, "side": 0.0, "height": 0.9, "fov": 2.0, "lag": 7.0},
	&"glide": {"distance": 7.5, "side": 0.0, "height": 2.4, "fov": 6.0, "lag": 7.0},
	&"downed": {"distance": 4.4, "side": 0.0, "height": 0.75, "fov": -4.0, "lag": 6.0},
	&"fight": {"distance": 3.0, "side": 0.3, "height": 1.5, "fov": 2.0, "lag": 14.0},
}
const PITCH_MIN: float = -1.35
const PITCH_MAX: float = 1.2
const MOUSE_RADIANS: float = 0.0024
const STICK_RATE: Vector2 = Vector2(3.1, 2.1)
const STICK_BOOST: float = 2.0
const STICK_DEAD_ZONE: float = 0.14
const PROBE_RADIUS: float = 0.18
const BLEND: float = 9.0
const SHAKE_DECAY: float = 1.7
const SHAKE_ANGLES: Vector3 = Vector3(0.07, 0.06, 0.09)
const RECOIL_RETURN: float = 7.5
## The view glides over from a vehicle's camera instead of cutting.
const HANDOFF_SECONDS: float = 0.5
const HANDOFF_RANGE: float = 16.0

var yaw: float = 0.0
var pitch: float = -0.12
## +1 looks over the right shoulder, -1 over the left.
var shoulder: float = 1.0
var first_person: bool = false
## True after the last look input came from a gamepad.
var using_pad: bool = false

var _player: Player = null
var _mode: Dictionary = MODES[&"normal"].duplicate()
var _pivot: Vector3 = Vector3.ZERO
var _side_blend: float = 1.0
var _reach: float = 3.3
var _fov: float = 75.0
var _trauma: float = 0.0
var _recoil: Vector2 = Vector2.ZERO
var _recoil_goal: Vector2 = Vector2.ZERO
var _noise: FastNoiseLite = FastNoiseLite.new()
var _clock: float = 0.0
var _stick_held: float = 0.0
var _behind: bool = false
var _eye_blend: float = 0.0
var _probe: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
var _handoff: Dictionary = {}
var _handoff_left: float = 0.0

@onready var _camera: Camera3D = $Camera


func setup(player: Player) -> void:
	_player = player
	top_level = true
	process_priority = 20
	_noise.frequency = 1.0
	var sphere := SphereShape3D.new()
	sphere.radius = PROBE_RADIUS
	_probe.shape = sphere
	_probe.collision_mask = Layers.WORLD | Layers.VEHICLE
	_probe.exclude = [player.get_rid()]
	_camera.near = 0.06
	_camera.far = 6000.0
	_fov = float(Settings.value(&"fov"))
	snap()


## The view on screen right now, whoever owns it. Take it before the other
## camera is switched off and hand it to make_current().
func on_screen() -> Dictionary:
	var shown := get_viewport().get_camera_3d()
	if shown == null or shown == _camera:
		return {}
	return {"view": shown.global_transform, "fov": shown.fov}


## Re-activates this camera (after leaving a vehicle or a cutscene). With
## `from` it keeps the heading of the other view and glides over from there.
func make_current(from: Dictionary = {}) -> void:
	_handoff = from
	_handoff_left = 0.0
	if not from.is_empty():
		var ahead: Vector3 = -(from["view"] as Transform3D).basis.z
		look(PlayerMotion.yaw_of(ahead), clampf(asin(clampf(ahead.y, -1.0, 1.0)), -0.45, 0.2))
	_camera.make_current()
	snap()
	if from.is_empty():
		return
	if (from["view"] as Transform3D).origin.distance_to(eye()) < HANDOFF_RANGE:
		_handoff_left = HANDOFF_SECONDS
		_glide_in(0.0)


func look(new_yaw: float, new_pitch: float) -> void:
	yaw = wrapf(new_yaw, -PI, PI)
	pitch = clampf(new_pitch, PITCH_MIN, PITCH_MAX)


## Jumps to the ideal position without smoothing (teleports).
func snap() -> void:
	if _player == null or not is_inside_tree():
		return
	_pivot = _player.visual.smooth_position() + Vector3.UP * float(_mode["height"])
	_reach = _mode["distance"]
	_place(0.0)


# --- effects -----------------------------------------------------------------


## strength 0..1; repeated calls add up to 1.
func shake(strength: float) -> void:
	_trauma = clampf(_trauma + strength, 0.0, 1.0)
	_rumble(strength, 0.12 + strength * 0.3)


## Shake that fades with distance: explosions, heavy machinery.
func shake_at(at: Vector3, strength: float, radius: float = 40.0) -> void:
	var gap := global_position.distance_to(at)
	shake(strength * pow(clampf(1.0 - gap / radius, 0.0, 1.0), 1.5))


## Weapon climb in degrees. Most of it settles back on its own.
func kick(up: float, side: float) -> void:
	_recoil_goal += Vector2(deg_to_rad(side), deg_to_rad(up))


func _rumble(strength: float, seconds: float) -> void:
	if using_pad and strength > 0.04 and PlayerInput.pref(&"vibration", true):
		var amount := clampf(strength * 1.6, 0.0, 1.0)
		Input.start_joy_vibration(0, amount, amount * amount, seconds)


# --- queries -----------------------------------------------------------------


func view_basis() -> Basis:
	return Basis.from_euler(Vector3(pitch, yaw, 0.0))


func forward() -> Vector3:
	return -_camera.global_basis.z


func eye() -> Vector3:
	return _camera.global_position


func current_fov() -> float:
	return _camera.fov


## Looking out of the body's own eyes (not through a lens).
func is_first_person() -> bool:
	return first_person and _eye_blend > 0.6 and not _player.equipment.uses_lens()


func camera_node() -> Camera3D:
	return _camera


## World point under the middle of the screen. The ray starts beside the
## player so nothing between camera and body can catch it.
func aim_point(reach: float, mask: int = Layers.HITTABLE) -> Dictionary:
	var ahead := forward()
	var skip := maxf((_player.global_position - eye()).dot(ahead), 0.0) + 0.2
	var from := eye() + ahead * skip
	var query := PhysicsRayQueryParameters3D.create(from, from + ahead * reach, mask)
	query.exclude = [_player.get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty():
		return {"position": from + ahead * reach, "collider": null}
	return hit


# --- input -------------------------------------------------------------------


func _unhandled_input(event: InputEvent) -> void:
	if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED or not _listens():
		return
	var motion := event as InputEventMouseMotion
	if motion == null:
		return
	using_pad = false
	var scale := MOUSE_RADIANS * float(Settings.value(&"mouse_sensitivity")) * _zoom_scale()
	turn(-motion.screen_relative.x * scale, -motion.screen_relative.y * scale)


## Turns the view (radians); respects the invert settings.
func turn(by_yaw: float, by_pitch: float) -> void:
	if Settings.value(&"invert_y"):
		by_pitch = -by_pitch
	if PlayerInput.pref(&"invert_x", false):
		by_yaw = -by_yaw
	yaw = wrapf(yaw + by_yaw, -PI, PI)
	pitch = clampf(pitch + by_pitch, PITCH_MIN, PITCH_MAX)


func _listens() -> bool:
	return _player != null and _player.is_control_enabled() and _camera.current


func _zoom_scale() -> float:
	return CameraFeel.zoom_sensitivity(_camera.fov, float(Settings.value(&"fov")))


func _read_stick(delta: float) -> void:
	if not _listens():
		return
	var raw := Input.get_vector("look_left", "look_right", "look_up", "look_down")
	var stick := CameraFeel.stick_response(raw, STICK_DEAD_ZONE, 1.9)
	if stick.is_zero_approx():
		_stick_held = 0.0
		return
	using_pad = true
	_stick_held = _stick_held + delta if raw.length() > 0.92 else 0.0
	var boost := 1.0 + STICK_BOOST * CameraFeel.turn_boost(_stick_held, 0.22, 0.4)
	var rate := STICK_RATE * float(PlayerInput.pref(&"stick_sensitivity", 1.0)) * _zoom_scale()
	var assist := _player.equipment.aim_friction()
	turn(-stick.x * rate.x * boost * assist * delta, -stick.y * rate.y * assist * delta)


# --- frame -------------------------------------------------------------------


func _process(delta: float) -> void:
	if _player == null or not _camera.current:
		return
	_clock += delta
	_read_stick(delta)
	if using_pad and _listens():
		var pull := _player.equipment.aim_pull(delta)
		yaw = wrapf(yaw + pull.x, -PI, PI)
		pitch = clampf(pitch + pull.y, PITCH_MIN, PITCH_MAX)
	_blend_mode(delta)
	_settle_recoil(delta)
	_trauma = maxf(_trauma - SHAKE_DECAY * delta, 0.0)
	_follow(delta)
	_place(delta)
	if _handoff_left > 0.0:
		_glide_in(delta)


## Buttons belong to the physics tick that read them; a frame could see the
## same press twice.
func _physics_process(_delta: float) -> void:
	if _player == null or not _camera.current:
		return
	var input := _player.input
	var aiming := _player.equipment.is_aiming()
	if input.look_behind_pressed and aiming:
		shoulder = -shoulder
	_behind = input.look_behind_held and not aiming
	if input.camera_mode_pressed and _player.state.allows_equipment():
		first_person = not first_person


func _blend_mode(delta: float) -> void:
	var wanted: Dictionary = MODES[_mode_id()]
	for key: String in ["distance", "side", "height", "fov", "lag"]:
		_mode[key] = CameraFeel.exp_smoothed(_mode[key], wanted[key], BLEND, delta)
	_side_blend = CameraFeel.exp_smoothed(_side_blend, shoulder, 10.0, delta)
	var eye_wanted := 1.0 if uses_eye_view() else 0.0
	_eye_blend = move_toward(_eye_blend, eye_wanted, delta * 7.0)
	var base := float(Settings.value(&"fov"))
	var target := base + float(_mode["fov"])
	var zoom := _player.equipment.zoom()
	if zoom > 1.0:
		target = CameraFeel.fov_for_zoom(base, zoom)
	_fov = CameraFeel.exp_smoothed(_fov, target, 13.0, delta)
	_camera.fov = clampf(_fov, 3.0, 120.0)


func _mode_id() -> StringName:
	if _player.equipment.is_aiming():
		return &"aim_low" if _player.is_crouching() else &"aim"
	if _player.equipment.is_fighting():
		return &"fight"
	return _player.state.camera_mode()


## Between the other camera's place and ours, never behind a wall.
func _glide_in(delta: float) -> void:
	_handoff_left = maxf(_handoff_left - delta, 0.0)
	var share := smoothstep(0.0, 1.0, _handoff_left / HANDOFF_SECONDS)
	var goal := _camera.global_transform
	var view := goal.interpolate_with(_handoff["view"], share)
	_probe.collision_mask = Layers.WORLD
	view.origin = _sweep(_pivot, view.origin)
	_probe.collision_mask = Layers.WORLD | Layers.VEHICLE
	_camera.global_transform = view
	_camera.fov = lerpf(_camera.fov, _handoff["fov"], share)


## Eye view: first person on foot, or looking through a lens.
func uses_eye_view() -> bool:
	if _player.equipment.uses_lens():
		return true
	return first_person and _player.state.allows_equipment()


func _settle_recoil(delta: float) -> void:
	_recoil = _recoil.lerp(_recoil_goal, 1.0 - exp(-28.0 * delta))
	var kept := _recoil_goal * exp(-RECOIL_RETURN * delta)
	# A quarter of the climb stays: the player has to pull back down.
	var stays := (_recoil_goal - kept) * 0.25
	yaw = wrapf(yaw + stays.x, -PI, PI)
	pitch = clampf(pitch + stays.y, PITCH_MIN, PITCH_MAX)
	_recoil_goal = kept


func _follow(delta: float) -> void:
	var goal := _player.visual.smooth_position()
	goal.y += float(_mode["height"]) + _player.body.step_offset
	if _pivot.distance_squared_to(goal) > 36.0:
		_pivot = goal
	var lag: float = lerpf(_mode["lag"], 60.0, _eye_blend)
	_pivot = CameraFeel.exp_smoothed_vector(_pivot, goal, lag, delta)


func _place(delta: float) -> void:
	var turned := yaw + (PI if _behind else 0.0) + _recoil.x
	var view := Basis.from_euler(Vector3(clampf(pitch + _recoil.y, -1.5, 1.5), turned, 0.0))
	var wanted: float = _mode["distance"]
	# Squeezed against a wall it leans out further, so the body never fills
	# the picture.
	var squeezed := 1.0 - clampf(_reach / wanted, 0.0, 1.0)
	var side: float = (float(_mode["side"]) + squeezed * 0.3) * _side_blend
	var from := _sweep(_pivot, _pivot + view.x * side)
	var clear := _sweep(from, from + view.z * wanted).distance_to(from)
	if clear < _reach or delta <= 0.0:
		_reach = clear if delta <= 0.0 else CameraFeel.exp_smoothed(_reach, clear, 45.0, delta)
	else:
		_reach = CameraFeel.exp_smoothed(_reach, clear, 5.0, delta)
	var at := from + view.z * minf(_reach, clear)
	if _eye_blend > 0.0:
		at = at.lerp(_eye_point(view), smoothstep(0.0, 1.0, _eye_blend))
	_camera.global_transform = Transform3D(view * _shake_basis(), at)
	var hidden := _eye_blend > 0.6 or at.distance_to(_pivot) < 0.5
	_player.visual.set_shadow_only(hidden and not _player.is_in_vehicle())


func _eye_point(view: Basis) -> Vector3:
	var height := _player.body.height() - 0.16
	var feet := _player.visual.smooth_position()
	return feet + Vector3.UP * (height + _player.body.step_offset) - view.z * 0.1


func _shake_basis() -> Basis:
	if _trauma <= 0.0:
		return Basis.IDENTITY
	var amount := CameraFeel.shake_amount(_trauma)
	amount *= clampf(float(PlayerInput.pref(&"camera_shake", 1.0)), 0.0, 1.0)
	var t := _clock * 21.0
	return Basis.from_euler(
		(
			Vector3(
				_noise.get_noise_2d(t, 0.0) * SHAKE_ANGLES.x,
				_noise.get_noise_2d(t, 40.0) * SHAKE_ANGLES.y,
				_noise.get_noise_2d(t, 80.0) * SHAKE_ANGLES.z
			)
			* amount
			* 2.2
		)
	)


## Furthest point a small ball can travel from `from` toward `to`.
func _sweep(from: Vector3, to: Vector3) -> Vector3:
	if from.is_equal_approx(to):
		return from
	_probe.transform = Transform3D(Basis.IDENTITY, from)
	_probe.motion = to - from
	var result := get_world_3d().direct_space_state.cast_motion(_probe)
	return from + (to - from) * (result[0] if result.size() > 0 else 1.0)
