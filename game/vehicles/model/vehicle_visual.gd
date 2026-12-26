class_name VehicleVisual
extends Node3D
## The visible car: two distant models that always exist and, near the camera,
## the full model with moving parts. Knows nothing about physics; Vehicle and
## the traffic feed it. All colours, lamps and dents are per-instance shader
## values, so every vehicle shares three materials.

## Distance where each level gives way to the next, by quality setting.
const NEAR_END: Array[float] = [26.0, 38.0, 52.0, 75.0]
const MID_END: Array[float] = [70.0, 105.0, 140.0, 200.0]
const FAR_END: Array[float] = [230.0, 330.0, 430.0, 620.0]
const CABIN_SHARE: float = 0.6
const MARGIN: float = 2.0
const DENT_NAMES: Array[StringName] = [
	&"dent_0", &"dent_1", &"dent_2", &"dent_3", &"dent_4", &"dent_5"
]
## Never part of the closed shell.
const LOOSE_PARTS: Array[StringName] = [&"interior", &"steering", &"fork"]

static var _last_build: int = -1

var model: VehicleModel
var spec: VehicleSpec
## True while the full model exists.
var is_near: bool = false
var rim: StringName = &"rim_five"
var tyre: StringName = &"tyre_comfort"
var rim_color: Color = Color(0, 0, 0, 0)
var seat_color: Color = Color(0, 0, 0, 0)
## Extra ride height in metres (customisation); moves the body, not the wheels.
var lift: float = 0.0

var _far: Array[MeshInstance3D] = []
var _shell: MeshInstance3D = null
var _pieces: Dictionary = {}
var _gone: Dictionary = {}
var _angles: Dictionary = {}
var _body: Node3D
var _wheels: Array[Node3D] = []
var _spins: Array[Node3D] = []
var _values: Dictionary = {}
var _dents: Array[Vector4] = []
var _quality: int = 2
var _extras: Array[GeometryInstance3D] = []


func setup(new_spec: VehicleSpec) -> void:
	spec = new_spec
	model = VehicleModel.fetch(spec.build["model"])
	rim = spec.build.get("rim", &"rim_five")
	tyre = spec.build.get("tyre", &"tyre_comfort")
	seat_color = spec.build.get("seat_color", Color(0, 0, 0, 0))
	rim_color = spec.build.get("rim_color", Color(0, 0, 0, 0))
	_quality = clampi(int(Settings.value(&"quality")), 0, 3)
	_body = Node3D.new()
	_body.name = "Body"
	add_child(_body)
	for i in model.far.size():
		var node := _mesh_node(model.far[i], _body)
		node.name = "Far%d" % (i + 1)
		_far.append(node)
	_apply_ranges()


# --- detail ----------------------------------------------------------------------


func near_distance() -> float:
	return NEAR_END[_quality]


## Builds the full model, at most one vehicle per frame for the whole game.
func request_near() -> void:
	var frame := Engine.get_process_frames()
	if not is_near and _last_build != frame:
		_last_build = frame
		set_near(true)


## Builds or drops the full model.
func set_near(on: bool) -> void:
	if on == is_near:
		return
	is_near = on
	if on:
		_build_near()
	else:
		_drop_near()
	_apply_ranges()


func _build_near() -> void:
	if model.shell != null:
		_shell = _mesh_node(model.shell, _body)
		_shell.name = "Shell"
	for part in LOOSE_PARTS:
		if model.has_part(part):
			_add_piece(part)
	_build_wheels()
	if not _gone.is_empty() or _is_open():
		_split()
	_refresh_values()


func _drop_near() -> void:
	if _shell != null:
		_shell.queue_free()
		_shell = null
	for piece: Node in _pieces.values():
		piece.queue_free()
	_pieces.clear()
	for wheel in _wheels:
		wheel.queue_free()
	_wheels.clear()
	_spins.clear()


func _apply_ranges() -> void:
	var near := NEAR_END[_quality]
	var mid := MID_END[_quality]
	if _far.size() == 2:
		_range(_far[0], near if is_near else 0.0, mid)
		_range(_far[1], mid, FAR_END[_quality])
	if not is_near:
		return
	if _shell != null:
		_range(_shell, 0.0, near)
	for part: StringName in _pieces:
		var end := near * CABIN_SHARE if part in [&"interior", &"steering"] else near
		_range(_pieces[part], 0.0, end)
	for wheel in _wheels:
		for node in wheel.find_children("*", "MeshInstance3D", true, false):
			_range(node as MeshInstance3D, 0.0, near)


func _range(node: GeometryInstance3D, begin: float, end: float) -> void:
	node.visibility_range_begin = begin
	node.visibility_range_end = end
	node.visibility_range_begin_margin = MARGIN if begin > 0.0 else 0.0
	node.visibility_range_end_margin = MARGIN


func _mesh_node(mesh: Mesh, parent: Node3D) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.extra_cull_margin = 0.3
	parent.add_child(node)
	return node


func _add_piece(part: StringName) -> void:
	var node := _mesh_node(model.parts[part], _body)
	node.name = String(part)
	node.transform = model.rest[part]
	if part in [&"interior", &"steering"]:
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_pieces[part] = node


# --- moving parts ------------------------------------------------------------------


func has_part(part: StringName) -> bool:
	return model.has_part(part) and not _gone.has(part)


## Opens a door, bonnet or boot by an angle in radians (0 = closed).
func set_open(part: StringName, angle: float) -> void:
	if not model.has_part(part):
		return
	if absf(angle) < 0.002:
		if not _angles.has(part):
			return
		_angles.erase(part)
	else:
		_angles[part] = angle
	if not is_near:
		return
	if not _angles.is_empty() and _shell != null and _shell.visible:
		_split()
	var piece: Node3D = _pieces.get(part)
	if piece != null:
		piece.transform = _posed(part)
	if _angles.is_empty() and _gone.is_empty():
		_join()


func _is_open() -> bool:
	return not _angles.is_empty()


func _posed(part: StringName) -> Transform3D:
	var rest: Transform3D = model.rest[part]
	var angle: float = _angles.get(part, 0.0)
	if angle == 0.0:
		return rest
	var axis := Vector3.RIGHT
	var turn := angle
	match part:
		&"door_fl", &"door_rl":
			axis = Vector3.UP
			turn = -angle
		&"door_fr", &"door_rr":
			axis = Vector3.UP
		&"boot":
			match spec.build.get("boot", &"up"):
				&"side":
					axis = Vector3.UP
				&"down":
					turn = angle
				_:
					turn = -angle
		&"bumper_f", &"bumper_r":
			axis = Vector3.BACK
	return Transform3D(rest.basis * Basis(axis, turn), rest.origin)


## Swaps the joined shell for separate panels.
func _split() -> void:
	if _shell == null or not _shell.visible:
		return
	_shell.visible = false
	for part: StringName in model.parts:
		if part in LOOSE_PARTS or _gone.has(part) or _pieces.has(part):
			continue
		_add_piece(part)
		_range(_pieces[part], 0.0, NEAR_END[_quality])
		(_pieces[part] as Node3D).transform = _posed(part)
	_refresh_values()


func _join() -> void:
	if _shell == null or _shell.visible:
		return
	_shell.visible = true
	for part: StringName in _pieces.keys():
		if part not in LOOSE_PARTS:
			(_pieces[part] as Node).queue_free()
			_pieces.erase(part)


## Takes a panel off for good and returns its mesh and global transform.
func remove_part(part: StringName) -> Dictionary:
	if not has_part(part):
		return {}
	var at := global_transform * Transform3D(Basis(), Vector3.UP * lift) * _posed(part)
	_gone[part] = true
	_angles.erase(part)
	if is_near:
		_split()
		if _pieces.has(part):
			(_pieces[part] as Node).queue_free()
			_pieces.erase(part)
	return {
		"mesh": model.parts[part],
		"transform": at,
		"origin": (model.rest[part] as Transform3D).origin
	}


func restore_parts() -> void:
	_gone.clear()
	_angles.clear()
	if is_near:
		_join()


# --- wheels --------------------------------------------------------------------------


func _build_wheels() -> void:
	var spots := model.spots("wheels")
	var width: float = spec.build.get("tyre_width", 0.215)
	var rim_mesh := WheelLibrary.mesh(rim)
	var tyre_mesh := WheelLibrary.mesh(tyre)
	var brake_mesh := WheelLibrary.mesh(&"brake") if absf(spots[0].x) > 0.01 else null
	for spot: Vector3 in spots:
		var radius := spot.y
		var pivot := Node3D.new()
		pivot.position = spot
		add_child(pivot)
		var spin := Node3D.new()
		pivot.add_child(spin)
		var side := Basis() if spot.x >= 0.0 else Basis(Vector3.UP, PI)
		var core := radius * WheelLibrary.ratio(tyre)
		var rim_node := _mesh_node(rim_mesh, spin)
		rim_node.transform.basis = side * Basis.from_scale(Vector3(width, core, core))
		var tyre_node := _mesh_node(tyre_mesh, spin)
		tyre_node.transform.basis = side * Basis.from_scale(Vector3(width, radius, radius))
		if brake_mesh != null:
			var brake := _mesh_node(brake_mesh, pivot)
			brake.transform.basis = side * Basis.from_scale(Vector3(width * 0.8, core, core))
			brake.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_wheels.append(pivot)
		_spins.append(spin)


## height: wheel centre above the ground plane of the body; steer and spin in
## radians.
func set_wheel(index: int, height: float, steer: float, spin: float) -> void:
	if index >= _wheels.size():
		return
	var pivot := _wheels[index]
	var spot: Vector3 = model.spots("wheels")[index]
	pivot.transform = Transform3D(Basis(Vector3.UP, steer), Vector3(spot.x, height, spot.z))
	_spins[index].rotation.x = spin


func wheel_count() -> int:
	return model.spots("wheels").size()


## Changes rims or tyres on the fly (customisation).
func fit_wheels(new_rim: StringName, new_tyre: StringName, color: Color) -> void:
	rim = new_rim
	tyre = new_tyre
	rim_color = color
	if not is_near:
		return
	for wheel in _wheels:
		wheel.queue_free()
	_wheels.clear()
	_spins.clear()
	_build_wheels()
	_apply_ranges()
	_refresh_values()


## The steering wheel follows the front wheels with its own ratio.
func set_steering(angle: float) -> void:
	var wheel: Node3D = _pieces.get(&"steering")
	if wheel != null:
		var rest: Transform3D = model.rest[&"steering"]
		wheel.transform = Transform3D(rest.basis * Basis(Vector3.BACK, angle), rest.origin)
	var fork: Node3D = _pieces.get(&"fork")
	if fork != null:
		var rest: Transform3D = model.rest[&"fork"]
		fork.transform = Transform3D(rest.basis * Basis(Vector3.UP, angle), rest.origin)


## Body roll, pitch and heave relative to the physics frame are already in the
## vehicle transform; this only adds the ride height of the suspension kit.
func set_lift(metres: float) -> void:
	lift = metres
	_body.position.y = metres


# --- look -------------------------------------------------------------------------------


## One per-instance shader value for the whole vehicle.
func set_value(value_name: StringName, value: Vector4) -> void:
	if _values.get(value_name) == value:
		return
	_values[value_name] = value
	for node in _all_meshes():
		node.set_instance_shader_parameter(value_name, value)


func get_value(value_name: StringName) -> Vector4:
	return _values.get(value_name, Vector4.ZERO)


## Instruments live only in the cabin mesh (or on the fork of motorcycles).
func set_gauges(value: Vector4) -> void:
	for part: StringName in [&"interior", &"fork"]:
		var node: GeometryInstance3D = _pieces.get(part)
		if node != null:
			node.set_instance_shader_parameter(&"gauges", value)


## Impact points in vehicle space, w = depth. At most six are shown.
func set_dents(dents: Array[Vector4]) -> void:
	_dents = dents
	for node in _far:
		_send_dents(node, Vector3.ZERO)
	if _shell != null:
		_send_dents(_shell, Vector3.ZERO)
	for part: StringName in _pieces:
		if part not in LOOSE_PARTS:
			_send_dents(_pieces[part], (model.rest[part] as Transform3D).origin)


func _send_dents(node: GeometryInstance3D, origin: Vector3) -> void:
	for i in DENT_NAMES.size():
		var dent := _dents[i] if i < _dents.size() else Vector4.ZERO
		dent.x -= origin.x
		dent.y -= origin.y
		dent.z -= origin.z
		node.set_instance_shader_parameter(DENT_NAMES[i], dent)


## Bolt-on meshes that belong to the look (spoiler, taxi sign).
func add_extra(node: GeometryInstance3D) -> void:
	_body.add_child(node)
	_extras.append(node)
	for key: StringName in _values:
		node.set_instance_shader_parameter(key, _values[key])


func clear_extras() -> void:
	for node in _extras:
		node.queue_free()
	_extras.clear()


func body_node() -> Node3D:
	return _body


func _refresh_values() -> void:
	for node in _all_meshes():
		for key: StringName in _values:
			node.set_instance_shader_parameter(key, _values[key])
	var rims := Vector4(rim_color.r, rim_color.g, rim_color.b, rim_color.a)
	for spin in _spins:
		(spin.get_child(0) as GeometryInstance3D).set_instance_shader_parameter(&"second", rims)
	var cabin: GeometryInstance3D = _pieces.get(&"interior")
	if cabin != null:
		cabin.set_instance_shader_parameter(
			&"second", Vector4(seat_color.r, seat_color.g, seat_color.b, seat_color.a)
		)
	if not _dents.is_empty():
		set_dents(_dents)


func _all_meshes() -> Array[GeometryInstance3D]:
	var found: Array[GeometryInstance3D] = []
	found.append_array(_far)
	if _shell != null:
		found.append(_shell)
	for piece: GeometryInstance3D in _pieces.values():
		found.append(piece)
	for i in _wheels.size():
		found.append(_spins[i].get_child(0) as GeometryInstance3D)
		found.append(_spins[i].get_child(1) as GeometryInstance3D)
		if _wheels[i].get_child_count() > 1:
			found.append(_wheels[i].get_child(1) as GeometryInstance3D)
	found.append_array(_extras)
	return found
