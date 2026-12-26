class_name MapMeshes
extends RefCounted
## Turns polylines into ribbon meshes for shaders/map_line.gdshader: vertices
## on the centre line, normal * half width in UV, colour per vertex.

const CELL: float = 1024.0
const ROAD_COLORS: Dictionary = {
	&"dirt": Color("cfbd92"),
	&"road": Color("e4d9bd"),
	&"street": Color("ebe5d8"),
	&"avenue": Color("fbf4e6"),
	&"highway": Color("eab66c"),
}
## Drawing order: small roads first so big ones cross over them.
const ROAD_ORDER: Array[StringName] = [&"dirt", &"road", &"street", &"avenue", &"highway"]


## All roads of the island, one mesh per 1024 m cell.
static func roads(graph: RoadGraph) -> Array[ArrayMesh]:
	var cells: Dictionary = {}
	for type in ROAD_ORDER:
		for edge in graph.edges:
			if edge.type != type:
				continue
			var line := PackedVector2Array()
			for point in edge.points:
				line.append(Vector2(point.x, point.z))
			var cell := Vector2i((line[0] / CELL).floor())
			if not cells.has(cell):
				cells[cell] = _empty()
			_append_ribbon(cells[cell], line, edge.width * 0.5, ROAD_COLORS[type], true)
	var result: Array[ArrayMesh] = []
	for cell: Vector2i in cells:
		result.append(_mesh(cells[cell]))
	return result


## One line (GPS route). Returns null when there is nothing to draw.
static func ribbon(line: PackedVector2Array, half_width: float, color: Color) -> ArrayMesh:
	if line.size() < 2:
		return null
	var data := _empty()
	_append_ribbon(data, line, half_width, color, false)
	return _mesh(data) if not (data["points"] as PackedVector2Array).is_empty() else null


static func _empty() -> Dictionary:
	return {
		"points": PackedVector2Array(),
		"offsets": PackedVector2Array(),
		"colors": PackedColorArray(),
		"indices": PackedInt32Array(),
	}


static func _append_ribbon(
	data: Dictionary, line: PackedVector2Array, half: float, color: Color, square_ends: bool
) -> void:
	var points: PackedVector2Array = data["points"]
	var offsets: PackedVector2Array = data["offsets"]
	var colors: PackedColorArray = data["colors"]
	var indices: PackedInt32Array = data["indices"]
	var base := points.size()
	var count := line.size()
	for i in count:
		var before := line[maxi(i - 1, 0)]
		var after := line[mini(i + 1, count - 1)]
		var into := before.direction_to(line[i]) if i > 0 else line[i].direction_to(after)
		var out := line[i].direction_to(after) if i < count - 1 else into
		var along := (into + out).normalized()
		if along == Vector2.ZERO:
			along = into
		var normal := Vector2(-along.y, along.x)
		var stretch := 1.0 / clampf(normal.dot(Vector2(-into.y, into.x)), 0.5, 1.0)
		var at := line[i]
		if square_ends and (i == 0 or i == count - 1):
			at += along * (half if i > 0 else -half)
		points.append_array([at, at])
		offsets.append_array([normal * half * stretch, -normal * half * stretch])
		colors.append_array([color, color])
	for i in count - 1:
		var at := base + i * 2
		indices.append_array([at, at + 1, at + 2, at + 1, at + 3, at + 2])
	# Packed arrays inside a Dictionary are copied on write: store them back.
	data["points"] = points
	data["offsets"] = offsets
	data["colors"] = colors
	data["indices"] = indices


static func _mesh(data: Dictionary) -> ArrayMesh:
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = data["points"]
	arrays[Mesh.ARRAY_TEX_UV] = data["offsets"]
	arrays[Mesh.ARRAY_COLOR] = data["colors"]
	arrays[Mesh.ARRAY_INDEX] = data["indices"]
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(
		Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, Mesh.ARRAY_FLAG_USE_2D_VERTICES
	)
	return mesh
