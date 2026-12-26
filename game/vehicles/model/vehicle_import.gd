@tool
extends EditorScenePostImport
## Import step of every vehicle GLB (set in the .import files): assigns the
## shared materials, joins the closed body into one mesh for cheap drawing and
## stores marker points and collision points as metadata. Read back by
## VehicleModel.

const MATERIALS: Dictionary = {
	"paint": "res://vehicles/materials/paint.tres",
	"trim": "res://vehicles/materials/trim.tres",
	"glass": "res://vehicles/materials/glass.tres",
}
## Parts that never belong to the closed shell.
const SEPARATE: Array[StringName] = [&"interior", &"steering", &"fork", &"far_1", &"far_2"]


func _post_import(scene: Node) -> Object:
	var marks: Dictionary = {}
	var drop: Array[Node] = []
	for node in scene.get_children():
		var text := String(node.name)
		if text.begins_with("m_"):
			var label := text.trim_prefix("m_")
			label = label.left(label.rfind("_"))
			var spots: Array = marks.get_or_add(label, [])
			spots.append((node as Node3D).position)
			drop.append(node)
		elif node is MeshInstance3D:
			_assign((node as MeshInstance3D).mesh)
	scene.set_meta(&"marks", marks)
	for node in drop:
		scene.remove_child(node)
		node.free()
	if scene.has_node("far_2") and scene.has_node("body"):
		_add_shell(scene)
		_store_hulls(scene)
	return scene


func _assign(mesh: Mesh) -> void:
	for i in mesh.get_surface_count():
		var material := mesh.surface_get_material(i)
		if material != null and MATERIALS.has(material.resource_name):
			mesh.surface_set_material(i, load(MATERIALS[material.resource_name]))


func _add_shell(scene: Node) -> void:
	var joined := ArrayMesh.new()
	for look: String in MATERIALS:
		var tool := SurfaceTool.new()
		var found := false
		for node in scene.get_children():
			if node.name in SEPARATE or not node is MeshInstance3D:
				continue
			var part := node as MeshInstance3D
			for i in part.mesh.get_surface_count():
				var material := part.mesh.surface_get_material(i)
				if material.resource_path == MATERIALS[look]:
					tool.append_from(part.mesh, i, part.transform)
					found = true
		if found:
			tool.set_material(load(MATERIALS[look]))
			tool.commit(joined, Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES)
	var shell := MeshInstance3D.new()
	shell.name = "shell"
	shell.mesh = joined
	scene.add_child(shell)
	shell.owner = scene


## Support points of the lower body and of the cabin, for two convex shapes.
func _store_hulls(scene: Node) -> void:
	var points := PackedVector3Array()
	var mesh := (scene.get_node("far_2") as MeshInstance3D).mesh
	for i in mesh.get_surface_count():
		points.append_array(mesh.surface_get_arrays(i)[Mesh.ARRAY_VERTEX])
	var top := 0.0
	for point in points:
		top = maxf(top, point.y)
	var belt := top * 0.68
	var low := PackedVector3Array()
	var high := PackedVector3Array()
	for point in points:
		if point.y < belt:
			low.append(point)
		if point.y > belt * 0.92:
			high.append(point)
	scene.set_meta(&"hull_low", _support(low))
	scene.set_meta(&"hull_high", _support(high))
	scene.set_meta(&"top", top)


func _support(points: PackedVector3Array) -> PackedVector3Array:
	var found: Dictionary = {}
	for x in [-1.0, -0.4, 0.0, 0.4, 1.0]:
		for y in [-1.0, 0.0, 0.6, 1.0]:
			for z in [-1.0, -0.4, 0.0, 0.4, 1.0]:
				var way := Vector3(x, y, z)
				if way.is_zero_approx():
					continue
				var best := -INF
				var pick := Vector3.ZERO
				for point in points:
					var reach := way.dot(point)
					if reach > best:
						best = reach
						pick = point
				found[pick.snappedf(0.01)] = true
	return PackedVector3Array(found.keys())
