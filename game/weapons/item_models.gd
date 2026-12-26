class_name ItemModels
extends RefCounted
## Loads the 3D model of an item once and hands out instances. Every model
## shares one material (a texture atlas), so an item is a single draw call.
## An item without a model file (registered by a mission) gets a parcel.

const ATLAS: String = "res://inventory/models/item_%s.png"

static var _scenes: Dictionary = {}
static var _material: ORMMaterial3D = null


static func create(item: ItemDef) -> Node3D:
	var model := open(item.model)
	return model if model != null else _parcel()


## Instance of any model made with tools/gameplay/build_items.py, or null.
static func open(path: String) -> Node3D:
	if not _scenes.has(path):
		_scenes[path] = load(path) if ResourceLoader.exists(path) else null
		if _scenes[path] != null:
			_paint(_scenes[path])
	var scene: PackedScene = _scenes[path]
	return null if scene == null else scene.instantiate() as Node3D


## Meshes are shared by all instances, so painting one paints them all.
static func _paint(scene: PackedScene) -> void:
	var sample := scene.instantiate()
	for node in sample.find_children("*", "MeshInstance3D", true, false):
		var mesh := (node as MeshInstance3D).mesh
		for surface in mesh.get_surface_count():
			mesh.surface_set_material(surface, material())
	sample.free()


static func material() -> ORMMaterial3D:
	if _material == null:
		_material = ORMMaterial3D.new()
		_material.albedo_texture = load(ATLAS % "albedo")
		_material.orm_texture = load(ATLAS % "orm")
		_material.emission_enabled = true
		_material.emission_texture = load(ATLAS % "glow")
		_material.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
		_material.emission = Color.WHITE
		_material.emission_energy_multiplier = 1.6
		# Crease shading is baked into the vertex colours.
		_material.vertex_color_use_as_albedo = true
	return _material


static func _parcel() -> Node3D:
	var node := Node3D.new()
	var mesh := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(0.18, 0.1, 0.13)
	var paper := StandardMaterial3D.new()
	paper.albedo_color = Color(0.62, 0.47, 0.3)
	paper.roughness = 0.9
	box.material = paper
	mesh.mesh = box
	node.add_child(mesh)
	return node
