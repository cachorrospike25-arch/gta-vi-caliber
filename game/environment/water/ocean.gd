class_name Ocean
extends Node3D
## Draws the sea around the camera and the mountain lake, and runs the wave
## clock of WaterSurface.

const REACH: float = 5900.0
const LAKE_SHORE: float = 250.0

## The camera is below the surface.
var is_submerged: bool = false

var _sea: MeshInstance3D
var _lake: MeshInstance3D


func _ready() -> void:
	var ripples := _noise_map(true)
	var foam := _noise_map(false)
	_sea = _make_surface("Sea", MapLayout.SEA_LEVEL, ripples, foam)
	_lake = _make_surface("Lake", MapLayout.LAKE_LEVEL, ripples, foam)
	_lake.position = Vector3(MapLayout.LAKE_CENTER.x, 0.0, MapLayout.LAKE_CENTER.y)
	apply_quality()


func apply_quality() -> void:
	var cells: int = QualityProfile.current()["ocean_cells"]
	_sea.mesh = disc(cells * 2, cells * 2, 0.6, REACH)
	_lake.mesh = disc(cells, cells, 4.0, LAKE_SHORE)


## Rings that grow with the distance: fine under the camera, coarse far away.
static func disc(rings: int, spokes: int, first: float, last: float) -> ArrayMesh:
	var points := PackedVector3Array([Vector3.ZERO])
	var indices := PackedInt32Array()
	for ring in rings:
		var radius := first * pow(last / first, float(ring) / (rings - 1))
		for spoke in spokes:
			var angle := TAU * (spoke + 0.5 * (ring % 2)) / spokes
			points.append(Vector3(cos(angle) * radius, 0.0, sin(angle) * radius))
	for spoke in spokes:
		var next := (spoke + 1) % spokes
		indices.append_array([0, 1 + spoke, 1 + next])
		for ring in rings - 1:
			var a := 1 + ring * spokes
			var b := a + spokes
			var shift := ring % 2
			var inner := a + spoke
			var inner_next := a + next
			var outer := b + (spoke + shift) % spokes
			var outer_before := b + (spoke + shift + spokes - 1) % spokes
			indices.append_array([inner, outer_before, outer, inner, outer, inner_next])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.custom_aabb = AABB(Vector3(-last, -8.0, -last), Vector3(last * 2.0, 60.0, last * 2.0))
	return mesh


func _process(delta: float) -> void:
	WaterSurface.clock += delta
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return
	var eye := camera.global_position
	_sea.position = Vector3(eye.x, 0.0, eye.z)
	_lake.visible = eye.distance_to(_lake.position) < 4000.0
	is_submerged = eye.y < WaterSurface.height_at(eye.x, eye.z)
	for surface: MeshInstance3D in [_sea, _lake]:
		var material: ShaderMaterial = surface.material_override
		var level: float = MapLayout.SEA_LEVEL if surface == _sea else MapLayout.LAKE_LEVEL
		material.set_shader_parameter("time", WaterSurface.clock)
		material.set_shader_parameter("strength", WaterSurface.strength(level))
		material.set_shader_parameter("eye", eye)


func _make_surface(
	title: String, level: float, ripples: Texture2D, foam: Texture2D
) -> MeshInstance3D:
	var material := ShaderMaterial.new()
	material.shader = load("res://environment/water/water.gdshader")
	material.set_shader_parameter("trains", WaterSurface.trains())
	material.set_shader_parameter("level", level)
	material.set_shader_parameter("ripples", ripples)
	material.set_shader_parameter("foam_noise", foam)
	var surface := MeshInstance3D.new()
	surface.name = title
	surface.material_override = material
	surface.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(surface)
	return surface


func _noise_map(as_normal: bool) -> NoiseTexture2D:
	var noise := FastNoiseLite.new()
	noise.seed = 71 if as_normal else 12
	noise.noise_type = (
		FastNoiseLite.TYPE_SIMPLEX_SMOOTH if as_normal else FastNoiseLite.TYPE_CELLULAR
	)
	noise.frequency = 0.018 if as_normal else 0.03
	noise.fractal_octaves = 4
	var map := NoiseTexture2D.new()
	map.width = 256
	map.height = 256
	map.seamless = true
	map.generate_mipmaps = true
	map.as_normal_map = as_normal
	map.bump_strength = 6.0
	map.noise = noise
	return map
