class_name CharacterFabric
extends RefCounted
## Fabrics: how the shared cloth shader is set for each kind of material.

const FOLDER := "res://characters/assets/fabric/"
const SHADER := "res://characters/shaders/cloth.gdshader"
## weave texture, repeats per metre, weave depth, roughness, specular, sheen,
## metallic
const KINDS: Dictionary = {
	&"cotton": ["jersey", 34.0, 0.45, 0.90, 0.22, 0.20, 0.0],
	&"knit": ["jersey", 20.0, 0.80, 0.94, 0.18, 0.35, 0.0],
	&"shirting": ["plain", 26.0, 0.35, 0.82, 0.28, 0.15, 0.0],
	&"linen": ["plain", 15.0, 0.60, 0.92, 0.20, 0.20, 0.0],
	&"suit": ["denim", 30.0, 0.35, 0.80, 0.28, 0.28, 0.0],
	&"denim": ["denim", 18.0, 0.70, 0.90, 0.22, 0.12, 0.0],
	&"canvas": ["canvas", 22.0, 0.50, 0.80, 0.30, 0.10, 0.0],
	&"nylon": ["canvas", 30.0, 0.30, 0.52, 0.42, 0.15, 0.0],
	&"leather": ["leather", 16.0, 0.55, 0.42, 0.50, 0.0, 0.0],
	&"rubber": ["leather", 26.0, 0.30, 0.62, 0.40, 0.0, 0.0],
	&"straw": ["plain", 9.0, 1.00, 0.78, 0.30, 0.10, 0.0],
	&"plastic": ["canvas", 8.0, 0.0, 0.30, 0.55, 0.0, 0.0],
	&"metal": ["canvas", 8.0, 0.0, 0.32, 0.6, 0.0, 0.85],
}

static var _shared: Dictionary = {}


## New material of a fabric (the caller adds the garment's detail map).
static func material(kind: StringName) -> ShaderMaterial:
	var values: Array = KINDS.get(kind, KINDS[&"cotton"])
	var result := ShaderMaterial.new()
	result.shader = _texture(SHADER)
	result.set_shader_parameter(&"weave_map", _texture("%sweave_%s.png" % [FOLDER, values[0]]))
	result.set_shader_parameter(&"weave_tiles", values[1])
	result.set_shader_parameter(&"weave_strength", values[2])
	result.set_shader_parameter(&"roughness", values[3])
	result.set_shader_parameter(&"specular", values[4])
	result.set_shader_parameter(&"sheen", values[5])
	result.set_shader_parameter(&"metal", values[6])
	result.set_shader_parameter(&"motifs", _texture(FOLDER + "motifs.png"))
	result.set_shader_parameter(&"prints", _texture(FOLDER + "prints.png"))
	return result


static func _texture(path: String) -> Resource:
	if not _shared.has(path):
		_shared[path] = load(path)
	return _shared[path]
