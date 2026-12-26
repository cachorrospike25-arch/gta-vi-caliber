class_name ItemModels
extends RefCounted
## Loads the 3D model of an item once and hands out instances. An item
## without a model file (registered by a mission) gets a small parcel.

static var _scenes: Dictionary = {}


static func create(item: ItemDef) -> Node3D:
	var scene := _scene_for(item.model)
	if scene == null:
		return _parcel()
	return scene.instantiate() as Node3D


static func _scene_for(path: String) -> PackedScene:
	if not _scenes.has(path):
		_scenes[path] = load(path) if ResourceLoader.exists(path) else null
	return _scenes[path]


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
