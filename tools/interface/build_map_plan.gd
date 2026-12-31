extends SceneTree
## Step 3 of the chart: packs city_plan.json into game/interface/map/city_plan.res.
##   godot --headless --path game --script "$PWD/tools/interface/build_map_plan.gd" -- <field dir>

const CELL: float = 1024.0
const OUT: String = "res://interface/map/city_plan.res"
const SHADOW := Color(0.06, 0.09, 0.12, 0.34)

var _cells: Dictionary = {}


func _initialize() -> void:
	var arguments := OS.get_cmdline_user_args()
	var path := arguments[0].path_join("city_plan.json")
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
	for block: Array in data["blocks"]:
		_add(block, Vector2.ZERO, Color(String(block[0]), 0.92))
	for building: Array in data["buildings"]:
		var height := float(building[1])
		if height > 0.0:
			var reach := minf(1.5 + height * 0.16, 15.0)
			_add(building, Vector2(reach, reach), SHADOW)
	for building: Array in data["buildings"]:
		_add(building, Vector2.ZERO, Color(String(building[0])))
	var plan := MapPlan.new()
	for cell: Vector2i in _cells:
		plan.chunks.append(_mesh(_cells[cell]))
	var error := ResourceSaver.save(plan, OUT, ResourceSaver.FLAG_COMPRESS)
	print("city plan: %d chunks, %s" % [plan.chunks.size(), error_string(error)])
	quit(0 if error == OK else 1)


func _add(entry: Array, offset: Vector2, color: Color) -> void:
	var quad := PackedVector2Array()
	for i in 4:
		quad.append(Vector2(entry[2 + i * 2], entry[3 + i * 2]) + offset)
	var cell := Vector2i((quad[0] / CELL).floor())
	if not _cells.has(cell):
		_cells[cell] = {"points": PackedVector2Array(), "colors": PackedColorArray()}
	# Packed arrays inside a Dictionary are copied on write: store them back.
	var points: PackedVector2Array = _cells[cell]["points"]
	var colors: PackedColorArray = _cells[cell]["colors"]
	points.append_array(quad)
	colors.append_array([color, color, color, color])
	_cells[cell]["points"] = points
	_cells[cell]["colors"] = colors


func _mesh(cell: Dictionary) -> ArrayMesh:
	var points: PackedVector2Array = cell["points"]
	var indices := PackedInt32Array()
	for i in points.size() / 4:
		var at := i * 4
		indices.append_array([at, at + 1, at + 2, at, at + 2, at + 3])
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_COLOR] = cell["colors"]
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(
		Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, Mesh.ARRAY_FLAG_USE_2D_VERTICES
	)
	return mesh
