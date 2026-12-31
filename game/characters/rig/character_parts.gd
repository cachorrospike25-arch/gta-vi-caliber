class_name CharacterParts
extends RefCounted
## Shared meshes, skeletons and materials of all characters. The imported
## scenes are opened once; every rig then points at the same resources.

const FOLDER := "res://characters/assets/"
const SHADERS := "res://characters/shaders/"
## File -> prefix of its mesh keys.
const FILES: Dictionary = {
	&"male_body": "male/",
	&"female_body": "female/",
	&"male_clothes": "male/",
	&"female_clothes": "female/",
	&"hair": "",
	&"accessories": "",
}
const DETAIL_MAPS := FOLDER + "clothes/%s_%s.png"

static var _meshes: Dictionary = {}
static var _loaded: Dictionary = {}
static var _skins: Dictionary = {}
static var _skeletons: Dictionary = {}
static var _shape_index: Dictionary = {}
static var _materials: Dictionary = {}


## Mesh by key ("male/head_0", "short_1") or null.
static func mesh(key: String) -> Mesh:
	if not _meshes.has(key):
		_open_for(key)
	return _meshes.get(key)


static func has_mesh(key: String) -> bool:
	return mesh(key) != null


## Bind poses shared by every part of a body.
static func skin(body: StringName) -> Skin:
	_open(StringName("%s_body" % body))
	return _skins.get(body)


## Fresh skeleton in rest pose.
static func skeleton(body: StringName) -> Skeleton3D:
	_open(StringName("%s_body" % body))
	var result := Skeleton3D.new()
	var bones: Array = _skeletons[body]
	for bone: Dictionary in bones:
		var index := result.add_bone(bone["name"])
		result.set_bone_parent(index, bone["parent"])
		result.set_bone_rest(index, bone["rest"])
	result.reset_bone_poses()
	return result


static func bone_names(body: StringName) -> PackedStringArray:
	_open(StringName("%s_body" % body))
	var result := PackedStringArray()
	for bone: Dictionary in _skeletons[body]:
		result.append(bone["name"])
	return result


## Shape name -> index of a mesh's blend shapes.
static func shape_index(of: Mesh) -> Dictionary:
	var key := of.get_instance_id()
	if not _shape_index.has(key):
		var result := {}
		for i in of.get_blend_shape_count():
			result[of.get_blend_shape_name(i)] = i
		_shape_index[key] = result
	return _shape_index[key]


static func is_loaded(file: StringName) -> bool:
	return _loaded.has(file)


## Opens everything now (loading screens, tests).
static func warm_up() -> void:
	for file: StringName in FILES:
		_open(file)
	for kind: StringName in [&"head", &"body", &"eyes", &"lashes", &"hair"]:
		material(kind)


## &"head", &"body", &"eyes", &"lashes", &"hair", &"far" ...
static func material(kind: StringName) -> ShaderMaterial:
	if not _materials.has(kind):
		_materials[kind] = _make_material(kind)
	return _materials[kind]


## Material of one garment on one body; fabric is a CharacterFabric id.
static func cloth_material(
	body: StringName, garment: StringName, fabric: StringName
) -> ShaderMaterial:
	var key := StringName("%s/%s/%s" % [body, garment, fabric])
	if not _materials.has(key):
		var result: ShaderMaterial = CharacterFabric.material(fabric)
		var path := DETAIL_MAPS % [body, garment]
		if ResourceLoader.exists(path):
			result.set_shader_parameter(&"detail_map", load(path))
		if body == &"female":
			# Lower neckline and shorter body than the shared default.
			result.set_shader_parameter(&"print_height", 1.13)
		_materials[key] = result
	return _materials[key]


static func _open_for(key: String) -> void:
	for file: StringName in FILES:
		var prefix: String = FILES[file]
		if prefix == "" and key.contains("/"):
			continue
		if key.begins_with(prefix) and not _loaded.has(file):
			_open(file)
			if _meshes.has(key):
				return


static func _open(file: StringName) -> void:
	if _loaded.has(file):
		return
	_loaded[file] = true
	var path := "%s%s.glb" % [FOLDER, file]
	if not ResourceLoader.exists(path):
		return
	var scene := (load(path) as PackedScene).instantiate()
	var prefix: String = FILES[file]
	for node: Node in scene.find_children("*", "Node3D", true, false):
		if node is Skeleton3D and String(file).ends_with("_body"):
			_read_skeleton(prefix.trim_suffix("/"), node as Skeleton3D)
		elif node is MeshInstance3D:
			var item := node as MeshInstance3D
			_meshes[prefix + String(item.name)] = item.mesh
			if item.skin != null and String(file).ends_with("_body"):
				_skins[StringName(prefix.trim_suffix("/"))] = item.skin
	scene.free()


static func _read_skeleton(body: StringName, source: Skeleton3D) -> void:
	var bones: Array = []
	for i in source.get_bone_count():
		(
			bones
			. append(
				{
					"name": source.get_bone_name(i),
					"parent": source.get_bone_parent(i),
					"rest": source.get_bone_rest(i),
				}
			)
		)
	_skeletons[body] = bones


static func _make_material(kind: StringName) -> ShaderMaterial:
	var result := ShaderMaterial.new()
	match kind:
		&"head", &"body":
			result.shader = load(SHADERS + "skin.gdshader")
			var head := kind == &"head"
			result.set_shader_parameter(&"is_head", head)
			result.set_shader_parameter(&"pore_scale", 11.0 if head else 26.0)
			result.set_shader_parameter(&"pores", load(FOLDER + "skin/skin_detail.png"))
			result.set_shader_parameter(&"tone_map", load(FOLDER + "skin/%s_tone.png" % kind))
			if head:
				result.set_shader_parameter(&"masks", load(FOLDER + "skin/head_masks.png"))
				result.set_shader_parameter(&"relief", load(FOLDER + "skin/head_normal.png"))
		&"hair":
			result.shader = load(SHADERS + "hair.gdshader")
			result.set_shader_parameter(&"strands", load(FOLDER + "hair/strands.png"))
		_:
			result.shader = load(SHADERS + "%s.gdshader" % kind)
	return result
