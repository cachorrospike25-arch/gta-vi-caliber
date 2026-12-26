class_name WheelLibrary
extends RefCounted
## Rims, tyres and brakes shared by all vehicles (models/wheels.glb). They are
## modelled with outer radius 1 and width 1, axle along +X, outside towards +X.

const PATH: String = "res://vehicles/models/wheels.glb"
## Rim radius as a share of the tyre radius.
const RATIO: Dictionary = {
	&"tyre_comfort": 0.655,
	&"tyre_sport": 0.76,
	&"tyre_offroad": 0.60,
	&"tyre_truck": 0.58,
	&"tyre_classic": 0.62,
	&"tyre_moto": 0.72,
	&"tyre_scooter": 0.60,
}

static var _meshes: Dictionary = {}


static func mesh(id: StringName) -> Mesh:
	if _meshes.is_empty():
		_read()
	return _meshes.get(id)


static func ratio(tyre: StringName) -> float:
	return RATIO.get(tyre, 0.66)


static func _read() -> void:
	var root: Node = (load(PATH) as PackedScene).instantiate()
	for node in root.get_children():
		if node is MeshInstance3D:
			_meshes[StringName(node.name)] = (node as MeshInstance3D).mesh
	root.free()
