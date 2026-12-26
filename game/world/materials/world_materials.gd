class_name WorldMaterials
extends RefCounted
## The handful of shared materials every tile uses, and the uniforms that
## follow clock and weather. Create and update on the main thread only.

const SHADERS: String = "res://world/materials/shaders/"
const TEXTURES: String = "res://world/assets/textures/"
## Lit windows by hour: [hour, home, office, shop, hotel].
const LIT: Array[Array] = [
	[0.0, 0.2, 0.12, 0.14, 0.3],
	[2.0, 0.07, 0.08, 0.08, 0.14],
	[5.0, 0.12, 0.08, 0.08, 0.14],
	[6.5, 0.34, 0.3, 0.2, 0.3],
	[8.0, 0.12, 0.65, 0.9, 0.15],
	[16.5, 0.1, 0.7, 0.95, 0.15],
	[18.5, 0.5, 0.75, 0.96, 0.5],
	[20.5, 0.68, 0.45, 0.9, 0.6],
	[22.5, 0.5, 0.2, 0.4, 0.5],
	[24.0, 0.2, 0.12, 0.14, 0.3],
]

static var facade: ShaderMaterial
static var facade_far: ShaderMaterial
static var surface: ShaderMaterial
static var surface_instanced: ShaderMaterial
static var signal_lamps: ShaderMaterial
static var glass: ShaderMaterial
static var signs: ShaderMaterial
static var ground: ShaderMaterial
static var lattice: ShaderMaterial
static var terrain: ShaderMaterial
static var terrain_far: ShaderMaterial
static var tile_mask: ImageTexture
## 0 by day, 1 at night; shared with lamps and interiors.
static var night: float = 0.0

static var _all: Array[ShaderMaterial] = []
## Materials that hide instances by distance or move with the wind.
static var _instanced: Array[ShaderMaterial] = []
static var _bases: Dictionary = {}
static var _ranged: Dictionary = {}
static var _wind := Vector3.INF
static var _named: Dictionary = {}
static var _mask_image: Image
static var _noise: Texture2D
static var _last := Vector2(-1.0, -1.0)


static func ensure_built() -> void:
	if facade != null:
		return
	_noise = load(TEXTURES + "noise.png")
	var walls := [load(TEXTURES + "walls_albedo.jpg"), load(TEXTURES + "walls_nrm.jpg")]
	var grounds := [load(TEXTURES + "ground_albedo.jpg"), load(TEXTURES + "ground_nrm.jpg")]
	var styles := FacadeStyles.build_texture()
	_mask_image = Image.create(MapLayout.TILES, MapLayout.TILES, false, Image.FORMAT_R8)
	tile_mask = ImageTexture.create_from_image(_mask_image)
	facade = _make("facade", walls, "wall")
	facade_far = _make("facade_far", walls, "wall")
	surface = _make("surface", walls, "wall")
	surface_instanced = _make("surface_instanced", walls, "wall")
	signal_lamps = _make("surface_signal", walls, "wall")
	glass = _make("glass", [], "")
	signs = _make("sign", [], "")
	lattice = _make("lattice", [], "")
	ground = _make("ground", grounds, "ground")
	terrain = _make("terrain", grounds, "ground")
	terrain_far = _make("terrain_far", grounds, "ground")
	if ResourceLoader.exists(TEXTURES + "signs.png"):
		signs.set_shader_parameter(&"atlas", load(TEXTURES + "signs.png"))
	for material: ShaderMaterial in [facade, facade_far]:
		material.set_shader_parameter(&"styles", styles)
	for material: ShaderMaterial in [facade_far, terrain_far]:
		material.set_shader_parameter(&"tile_mask", tile_mask)
	_named = {
		&"facade": facade,
		&"ground": ground,
		&"terrain": terrain,
		&"glass": glass,
		&"signs": signs,
		&"lattice": lattice,
	}
	var leaves := _make("foliage", [], "")
	var cards := _make("foliage_billboard", [], "")
	for material: ShaderMaterial in [leaves, cards]:
		material.set_shader_parameter(&"foliage_tex", load(TEXTURES + "foliage.png"))
	_bases = {
		&"props": surface_instanced,
		&"signal": signal_lamps,
		&"foliage": leaves,
		&"billboard": cards,
	}
	_last = Vector2(-1.0, -1.0)


## Variant of an instanced material that shows only between two distances.
## bands: starts to appear, fully there, starts to fade, gone (m).
static func ranged(base: StringName, bands: Vector4) -> ShaderMaterial:
	var key := [base, bands]
	if not _ranged.has(key):
		var material: ShaderMaterial = (_bases[base] as ShaderMaterial).duplicate()
		material.set_shader_parameter(&"lod_range", bands)
		_ranged[key] = material
		_instanced.append(material)
		_all.append(material)
	return _ranged[key]


static func by_name(name: StringName) -> ShaderMaterial:
	return _named.get(name, surface)


## Hides or shows the far version of a tile (it hides while the tile is built).
static func set_resident(tile: Vector2i, is_resident: bool) -> void:
	_mask_image.set_pixel(tile.x, tile.y, Color.WHITE if is_resident else Color.BLACK)
	tile_mask.update(_mask_image)


static func clear_mask() -> void:
	_mask_image.fill(Color.BLACK)
	tile_mask.update(_mask_image)


## Registers a material made by another part of the World module, so that it
## receives night, wetness and the noise texture.
static func adopt(material: ShaderMaterial) -> void:
	material.set_shader_parameter(&"noise_tex", _noise)
	_all.append(material)
	_last = Vector2(-1.0, -1.0)


## Called every frame by the streamer.
static func update(view_position: Vector3) -> void:
	var seconds := fmod(Time.get_ticks_msec() / 1000.0, 32.0)
	for material in _instanced:
		material.set_shader_parameter(&"view_pos", view_position)
	for key: Array in _ranged:
		if key[0] == &"signal":
			(_ranged[key] as ShaderMaterial).set_shader_parameter(&"signal_time", seconds)
	var wind := Vector3(Weather.wind.x, 0.0, Weather.wind.z)
	wind = wind.limit_length(16.0) / 16.0 + wind.normalized() * 0.05
	if not wind.is_equal_approx(_wind):
		_wind = wind
		for key: Array in _ranged:
			if key[0] == &"foliage":
				(_ranged[key] as ShaderMaterial).set_shader_parameter(&"wind_dir", wind)
	var now := Vector2(Clock.hour(), Weather.wetness)
	if absf(now.x - _last.x) < 0.01 and absf(now.y - _last.y) < 0.01:
		return
	_last = now
	night = night_at(now.x)
	var share := lit_share_at(now.x)
	for material in _all:
		material.set_shader_parameter(&"night", night)
		material.set_shader_parameter(&"wetness", now.y)
		material.set_shader_parameter(&"lit_share", share)


static func night_at(hour: float) -> float:
	return clampf(smoothstep(17.7, 18.7, hour) + 1.0 - smoothstep(5.2, 6.1, hour), 0.0, 1.0)


static func lit_share_at(hour: float) -> Vector4:
	for i in LIT.size() - 1:
		var a: Array = LIT[i]
		var b: Array = LIT[i + 1]
		if hour <= b[0]:
			var t: float = (hour - a[0]) / (b[0] - a[0])
			return Vector4(
				lerpf(a[1], b[1], t),
				lerpf(a[2], b[2], t),
				lerpf(a[3], b[3], t),
				lerpf(a[4], b[4], t)
			)
	return Vector4(0.2, 0.12, 0.14, 0.3)


static func _make(shader: String, textures: Array, prefix: String) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = load(SHADERS + shader + ".gdshader")
	material.set_shader_parameter(&"noise_tex", _noise)
	if textures.size() == 2:
		material.set_shader_parameter(StringName(prefix + "_albedo"), textures[0])
		material.set_shader_parameter(StringName(prefix + "_nrm"), textures[1])
	_all.append(material)
	return material
