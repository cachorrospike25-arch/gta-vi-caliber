class_name FxMaterials
extends RefCounted
## Shared materials for combat effects, built once.

const NET_SHADER: String = "res://weapons/fx/net.gdshader"
const RING_SHADER: String = "res://weapons/fx/ring.gdshader"
const TRACER_SHADER: String = "res://weapons/fx/tracer.gdshader"
const PUFF_SHADER: String = "res://weapons/fx/puff.gdshader"

static var _cache: Dictionary = {}


## Unshaded, bloom-bright colour.
static func glow(tint: Color, energy: float) -> StandardMaterial3D:
	var key := "glow%s%s" % [tint.to_html(), energy]
	if not _cache.has(key):
		var material := StandardMaterial3D.new()
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		material.albedo_color = tint
		material.emission_enabled = true
		material.emission = tint
		material.emission_energy_multiplier = energy
		_cache[key] = material
	return _cache[key]


## Soft lit billboard with a procedural cloud shape.
static func puff(tint: Color) -> ShaderMaterial:
	var key := "puff%s" % tint.to_html()
	if not _cache.has(key):
		var material := ShaderMaterial.new()
		material.shader = load(PUFF_SHADER)
		material.set_shader_parameter("tint", tint)
		_cache[key] = material
	return _cache[key]


static func net() -> ShaderMaterial:
	if not _cache.has("net"):
		var material := ShaderMaterial.new()
		material.shader = load(NET_SHADER)
		_cache["net"] = material
	return _cache["net"]


## A fresh instance: each tracer and ring animates its own parameters.
static func instance_of(shader_path: String) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = load(shader_path)
	return material


## Round soft dot for sparks and dust.
static func dot(additive: bool) -> StandardMaterial3D:
	var key := "dot%s" % additive
	if not _cache.has(key):
		var material := StandardMaterial3D.new()
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		material.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		material.billboard_keep_scale = true
		material.vertex_color_use_as_albedo = true
		material.albedo_texture = _dot_texture()
		if additive:
			material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
			material.emission_enabled = true
			material.emission = Color.WHITE
			material.emission_texture = _dot_texture()
			material.emission_energy_multiplier = 1.5
		_cache[key] = material
	return _cache[key]


static func _dot_texture() -> GradientTexture2D:
	if not _cache.has("dot_texture"):
		var fade := Gradient.new()
		fade.offsets = PackedFloat32Array([0.0, 0.35, 1.0])
		fade.colors = PackedColorArray(
			[Color(1, 1, 1, 1), Color(1, 1, 1, 0.55), Color(1, 1, 1, 0)]
		)
		var texture := GradientTexture2D.new()
		texture.gradient = fade
		texture.fill = GradientTexture2D.FILL_RADIAL
		texture.fill_from = Vector2(0.5, 0.5)
		texture.fill_to = Vector2(0.5, 0.0)
		texture.width = 64
		texture.height = 64
		_cache["dot_texture"] = texture
	return _cache["dot_texture"]
