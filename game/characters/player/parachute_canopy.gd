class_name ParachuteCanopy
extends Node3D
## The Albatroz: a small ram-air wing with lines, built in code. Opens with a
## snap, banks with the jumper and drifts off when released.

const CELLS: int = 9
const ROWS: int = 6
const SPAN: float = 7.2
const CHORD: float = 2.7
const LINE_LENGTH: float = 4.6
const ARC: float = 1.25
const OPEN_SECONDS: float = 0.55
const SHADER_PATH: String = "res://characters/player/canopy.gdshader"
const HARNESS: Array[Vector3] = [Vector3(-0.2, 1.45, 0.0), Vector3(0.2, 1.45, 0.0)]

static var _wing: ArrayMesh = null
static var _lines: ArrayMesh = null

var _tilt: Node3D = Node3D.new()


func _init() -> void:
	name = "Parachute"
	add_child(_tilt)
	var wing := MeshInstance3D.new()
	wing.mesh = _wing_mesh()
	_tilt.add_child(wing)
	var lines := MeshInstance3D.new()
	lines.mesh = _line_mesh()
	lines.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_tilt.add_child(lines)


func _ready() -> void:
	_tilt.scale = Vector3(0.12, 0.7, 0.3)
	var tween := create_tween()
	tween.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(_tilt, "scale", Vector3.ONE, OPEN_SECONDS)


## bank -1..1 leans the wing, pitch 1 dives and -1 flares.
func pose(bank: float, pitch: float) -> void:
	_tilt.rotation.z = lerp_angle(_tilt.rotation.z, -bank * 0.5, 0.12)
	_tilt.rotation.x = lerp_angle(_tilt.rotation.x, -pitch * 0.22, 0.12)


## Lets go of the jumper: the wing collapses downwind.
func release() -> void:
	var parent := get_parent()
	if parent == null or not is_inside_tree():
		queue_free()
		return
	reparent(CombatFx.world(self))
	var tween := create_tween().set_parallel()
	var drift := Weather.wind.limit_length(4.0) + Vector3(0.0, -1.6, 0.0)
	tween.tween_property(self, "global_position", global_position + drift * 1.6, 1.6)
	tween.tween_property(_tilt, "scale", Vector3(0.35, 0.05, 0.5), 1.5)
	tween.tween_property(_tilt, "rotation:x", 0.9, 1.5)
	tween.chain().tween_callback(queue_free)


# --- meshes ------------------------------------------------------------------


## Point on the wing: across -1..1, along 0 (front) .. 1 (back).
static func _wing_point(across: float, along: float, lower: bool) -> Vector3:
	var angle := across * ARC * 0.5
	var radius := SPAN / ARC
	var profile := sin(pow(along, 0.62) * PI) * 0.34 + 0.05
	var bulge := 0.09 * absf(sin((across + 1.0) * 0.5 * float(CELLS) * PI))
	var height := -0.04 if lower else profile + bulge * (1.0 - along * 0.5)
	var up := Vector3(sin(angle), cos(angle), 0.0)
	var middle := Vector3(0.0, 1.45 + LINE_LENGTH - radius, 0.0)
	var point := middle + up * (radius + height)
	point.z = (along - 0.42) * CHORD
	return point


static func _wing_mesh() -> ArrayMesh:
	if _wing != null:
		return _wing
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var columns := CELLS * 4
	for lower: bool in [false, true]:
		for column in columns:
			for row in ROWS:
				_add_patch(tool, column, row, columns, lower)
	tool.generate_normals()
	_wing = tool.commit()
	var cloth := ShaderMaterial.new()
	cloth.shader = load(SHADER_PATH)
	_wing.surface_set_material(0, cloth)
	return _wing


static func _add_patch(tool: SurfaceTool, column: int, row: int, columns: int, lower: bool) -> void:
	var corners: Array[Vector2] = [
		Vector2(column, row),
		Vector2(column + 1, row),
		Vector2(column + 1, row + 1),
		Vector2(column, row),
		Vector2(column + 1, row + 1),
		Vector2(column, row + 1)
	]
	if lower:
		corners.reverse()
	for corner in corners:
		var across := corner.x / float(columns) * 2.0 - 1.0
		var along := corner.y / float(ROWS)
		tool.set_uv(Vector2(corner.x / float(columns), along))
		tool.add_vertex(_wing_point(across, along, lower))


static func _line_mesh() -> ArrayMesh:
	if _lines != null:
		return _lines
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_LINES)
	for index in CELLS + 1:
		var across := float(index) / float(CELLS) * 2.0 - 1.0
		var hand := HARNESS[0] if across < 0.0 else HARNESS[1]
		for along: float in [0.08, 0.5, 0.92]:
			var riser := hand + Vector3(across * 0.25, 1.1, (along - 0.5) * 0.3)
			tool.add_vertex(hand)
			tool.add_vertex(riser)
			tool.add_vertex(riser)
			tool.add_vertex(_wing_point(across, along, true))
	_lines = tool.commit()
	var rope := StandardMaterial3D.new()
	rope.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rope.albedo_color = Color(0.2, 0.2, 0.22)
	_lines.surface_set_material(0, rope)
	return _lines
