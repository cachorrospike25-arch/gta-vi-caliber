class_name VehicleExtras
extends RefCounted
## Bolt-on parts of the workshop (spoilers, skirts) and the neon underglow.

const PATH: String = "res://vehicles/models/extras.glb"

static var _meshes: Dictionary = {}


static func fit(visual: VehicleVisual, spec: VehicleSpec, custom: Dictionary) -> void:
	visual.clear_extras()
	var wing: StringName = custom.get("spoiler", &"")
	if wing != &"":
		_bolt(visual, wing, visual.model.mark("wing", Vector3(0, spec.size.y, spec.size.z * 0.46)))
	_glow(visual, spec, custom.get("neon", Color(0, 0, 0, 0)))


static func _bolt(visual: VehicleVisual, id: StringName, at: Vector3) -> void:
	var mesh := mesh_of(id)
	if mesh == null:
		return
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.position = at
	node.scale.x = visual.spec.size.x / 1.8
	visual.add_extra(node)


static func mesh_of(id: StringName) -> Mesh:
	if _meshes.is_empty() and ResourceLoader.exists(PATH):
		var root: Node = (load(PATH) as PackedScene).instantiate()
		for node in root.get_children():
			if node is MeshInstance3D:
				_meshes[StringName(node.name)] = (node as MeshInstance3D).mesh
		root.free()
	return _meshes.get(id)


## A soft light under the sills; one lamp, no shadow.
static func _glow(visual: VehicleVisual, spec: VehicleSpec, color: Color) -> void:
	var node: OmniLight3D = visual.get_node_or_null(^"Neon")
	if color.a < 0.1:
		if node != null:
			node.queue_free()
		return
	if node == null:
		node = OmniLight3D.new()
		node.name = "Neon"
		node.shadow_enabled = false
		node.distance_fade_enabled = true
		node.distance_fade_begin = 45.0
		node.distance_fade_length = 15.0
		visual.add_child(node)
	node.light_color = Color(color, 1.0)
	node.light_energy = 2.6
	node.light_specular = 0.4
	node.omni_range = spec.size.z * 0.62
	node.omni_attenuation = 0.8
	node.position = Vector3(0.0, 0.16, 0.0)
