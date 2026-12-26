class_name VehicleModel
extends RefCounted
## Meshes and marker points of one vehicle, loaded once and shared by every
## copy. Built from res://vehicles/models/<name>.glb (see vehicle_import.gd).

const FOLDER: String = "res://vehicles/models/%s.glb"

static var _loaded: Dictionary = {}
static var _pending: Dictionary = {}

var name: String
## Part name -> Mesh, in the part's own space.
var parts: Dictionary = {}
## Part name -> Transform3D of the part when closed.
var rest: Dictionary = {}
## Everything closed, joined: body, doors, bonnet, boot, bumpers and glass.
var shell: Mesh
var far: Array[Mesh] = []
var marks: Dictionary = {}
var hull_low: PackedVector3Array
var hull_high: PackedVector3Array
var top: float = 1.5


## Shared model by file name; loads it now when it is not ready yet.
static func fetch(model_name: String) -> VehicleModel:
	if _loaded.has(model_name):
		return _loaded[model_name]
	var path := FOLDER % model_name
	if not ResourceLoader.exists(path):
		return null
	var scene: PackedScene = null
	if _pending.has(model_name):
		scene = ResourceLoader.load_threaded_get(path)
		_pending.erase(model_name)
	else:
		scene = load(path)
	var model := VehicleModel.new()
	model.name = model_name
	model._read(scene)
	_loaded[model_name] = model
	return model


## Starts loading in the background. True once fetch() will not block.
static func prepare(model_name: String) -> bool:
	if _loaded.has(model_name):
		return true
	var path := FOLDER % model_name
	if not _pending.has(model_name):
		if not ResourceLoader.exists(path):
			return true
		_pending[model_name] = true
		ResourceLoader.load_threaded_request(path)
		return false
	return ResourceLoader.load_threaded_get_status(path) != ResourceLoader.THREAD_LOAD_IN_PROGRESS


func has_part(part: StringName) -> bool:
	return parts.has(part)


## First marker of a kind, or `fallback`.
func mark(kind: String, fallback: Vector3 = Vector3.ZERO) -> Vector3:
	var spots: Array = marks.get(kind, [])
	return spots[0] if not spots.is_empty() else fallback


func spots(kind: String) -> Array:
	return marks.get(kind, [])


func _read(scene: PackedScene) -> void:
	var root := scene.instantiate()
	marks = root.get_meta(&"marks", {})
	hull_low = root.get_meta(&"hull_low", PackedVector3Array())
	hull_high = root.get_meta(&"hull_high", PackedVector3Array())
	top = root.get_meta(&"top", 1.5)
	for node in root.get_children():
		var part := node as MeshInstance3D
		if part == null:
			continue
		match part.name:
			&"shell":
				shell = part.mesh
			&"far_1", &"far_2":
				far.append(part.mesh)
			_:
				parts[part.name] = part.mesh
				rest[part.name] = part.transform
	root.free()
