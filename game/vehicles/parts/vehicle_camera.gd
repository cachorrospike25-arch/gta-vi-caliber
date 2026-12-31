class_name VehicleCamera
extends Node3D
## Camera while the player drives: near and far chase views, bonnet and cabin.
## `camera_mode` cycles, `look_behind` flips, mouse or right stick look round.

const MODES: Array[StringName] = [&"chase", &"far", &"hood", &"cabin"]
const RECENTER_SECONDS: float = 1.6

## Kept while the game runs, so the next vehicle opens in the same view.
static var mode_index: int = 0

var vehicle: Vehicle
var camera: Camera3D

var _yaw: float = 0.0
var _pitch: float = 0.0
var _idle: float = 9.0
var _distance: float = 6.0
var _heading: Vector3 = Vector3.FORWARD
var _speed_blend: float = 0.0
var _shake: float = 0.0
var _query: PhysicsRayQueryParameters3D
var _mouse: Vector2 = Vector2.ZERO


func setup(owner_vehicle: Vehicle) -> void:
	vehicle = owner_vehicle
	top_level = true
	camera = Camera3D.new()
	camera.near = 0.08
	camera.far = 6000.0
	add_child(camera)
	_query = PhysicsRayQueryParameters3D.new()
	_query.collision_mask = Layers.WORLD
	_query.exclude = [vehicle.get_rid()]
	_heading = -vehicle.global_basis.z
	_distance = _reach()
	_place(1.0)
	camera.make_current()


func mode() -> StringName:
	return MODES[mode_index]


func shake(strength: float) -> void:
	_shake = clampf(maxf(_shake, strength), 0.0, 1.0)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		_mouse += (event as InputEventMouseMotion).relative
	elif event.is_action_pressed("camera_mode"):
		mode_index = (mode_index + 1) % MODES.size()
		_yaw = 0.0
		_pitch = 0.0
		_distance = _reach()
		vehicle.on_camera_mode(mode())


func _physics_process(delta: float) -> void:
	if not camera.current:
		return
	_look(delta)
	var speed := vehicle.linear_velocity.length()
	_speed_blend = lerpf(_speed_blend, clampf(speed / 62.0, 0.0, 1.0), 1.0 - exp(-4.0 * delta))
	_shake = move_toward(_shake, 0.0, delta * 1.8)
	_place(delta)
	var base: float = Settings.value(&"fov")
	var kick := 14.0 if mode_index < 2 else 7.0
	camera.fov = clampf(base * 0.92 + kick * _speed_blend, 40.0, 110.0)


func _look(delta: float) -> void:
	var stick := Vector2(
		Input.get_axis("look_left", "look_right"), Input.get_axis("look_up", "look_down")
	)
	stick *= float(UiPrefs.read(&"stick_sensitivity"))
	var turn := stick * 2.6 * delta + _mouse * float(Settings.value(&"mouse_sensitivity")) * 0.6
	_mouse = Vector2.ZERO
	if bool(Settings.value(&"invert_y")):
		turn.y = -turn.y
	if bool(UiPrefs.read(&"invert_x")):
		turn.x = -turn.x
	if turn.length() > 0.0005:
		_idle = 0.0
		_yaw = wrapf(_yaw - turn.x, -PI, PI)
		_pitch = clampf(_pitch - turn.y, -0.55, 0.9)
	else:
		_idle += delta
		if _idle > RECENTER_SECONDS and vehicle.linear_velocity.length() > 2.0:
			var ease_back := 1.0 - exp(-2.6 * delta)
			_yaw = lerp_angle(_yaw, 0.0, ease_back)
			_pitch = lerpf(_pitch, 0.0, ease_back)


func _reach() -> float:
	var size := vehicle.spec.size
	var base := size.z * 0.62 + 2.7 + size.y * 0.35
	return base * (1.5 if mode() == &"far" else 1.0)


func _place(delta: float) -> void:
	var behind := Input.is_action_pressed("look_behind")
	match mode():
		&"hood":
			_mount(vehicle.visual.model.mark("hood_eye", Vector3(0, 1.1, -0.6)), behind)
		&"cabin":
			_mount(vehicle.visual.model.mark("eye", Vector3(-0.36, 1.2, 0.2)), behind)
		_:
			_chase(delta, behind)


func _mount(at: Vector3, behind: bool) -> void:
	var basis := vehicle.global_basis
	var spot := at + Vector3.UP * vehicle.visual.lift
	var yaw := _yaw + (PI if behind else 0.0)
	var look := basis * Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, _pitch * 0.7)
	global_transform = Transform3D(look.orthonormalized(), vehicle.global_transform * spot)
	_jitter(0.25)


func _chase(delta: float, behind: bool) -> void:
	var motion := vehicle.linear_velocity
	var ahead := -vehicle.global_basis.z
	# Follow the direction of travel, so slides show the car's flank.
	if motion.length() > 4.0 and motion.normalized().dot(ahead) > 0.2:
		ahead = (ahead * 0.55 + motion.normalized() * 0.45).normalized()
	ahead.y *= 0.45
	var follow := 1.0 - exp(-(6.5 + _speed_blend * 3.0) * delta)
	_heading = _heading.lerp(ahead.normalized(), follow).normalized()
	if _heading.length() < 0.5:
		_heading = ahead.normalized()
	var way := _heading.rotated(Vector3.UP, _yaw + (PI if behind else 0.0))
	var size := vehicle.spec.size
	var focus := vehicle.global_position + Vector3.UP * (size.y * 0.72 + 0.35)
	var side := way.cross(Vector3.UP).normalized()
	var tilt := 0.20 - _pitch
	var back := (-way).rotated(side, -tilt)
	var wanted := _reach() * (1.0 + _speed_blend * 0.10)
	_query.from = focus
	_query.to = focus + back * (wanted + 0.35)
	var hit := vehicle.get_world_3d().direct_space_state.intersect_ray(_query)
	if not hit.is_empty():
		wanted = maxf(focus.distance_to(hit["position"]) - 0.35, 1.2)
		_distance = minf(_distance, wanted)
	_distance = lerpf(_distance, wanted, 1.0 - exp(-5.0 * delta))
	global_position = focus + back * _distance
	look_at(focus + way * 1.4 + Vector3.UP * 0.1)
	_jitter(1.0)


func _jitter(scale_by: float) -> void:
	var rough := _shake * _shake * scale_by + _speed_blend * _speed_blend * 0.012 * scale_by
	if rough < 0.001:
		camera.transform = Transform3D.IDENTITY
		return
	var time := Time.get_ticks_msec() * 0.001
	camera.position = (Vector3(sin(time * 41.0), sin(time * 53.0 + 1.0), 0.0) * rough * 0.10)
	camera.rotation = Vector3(sin(time * 47.0), sin(time * 37.0), 0.0) * rough * 0.018
