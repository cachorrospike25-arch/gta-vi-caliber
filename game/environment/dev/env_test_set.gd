class_name EnvTestSet
extends Node3D
## Dev only: a light stand-in for the World module (terrain patch from
## MapLayout, a street of boxes with lamps and neon, trees, palms, a pier), so
## light, water and weather can be judged without the real city.

const GRID: int = 180

var _surface: Shader = load("res://environment/dev/test_ground.gdshader")
var _rng := RandomNumberGenerator.new()


func build(place: String, at: Vector3) -> void:
	_rng.seed = 5
	add_child(_terrain(Vector2(at.x, at.z)))
	match place:
		"city":
			_street(at)
		"forest":
			_trees(at)
		"beach", "west", "shore", "moon":
			_pier()
			_palms(at)
		"port":
			_street(Vector3(1500, 5, 2200))
		"hill":
			_street(Vector3(-500, 5, 1200))


func _process(_delta: float) -> void:
	for lamp: Light3D in get_tree().get_nodes_in_group("test_lamps"):
		lamp.visible = Clock.is_night() or Clock.hour() > 18.0


func _material(porosity: float, roughness: float, windows: bool = false) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = _surface
	material.set_shader_parameter("porosity", porosity)
	material.set_shader_parameter("roughness_dry", roughness)
	material.set_shader_parameter("windows", 1.0 if windows else 0.0)
	return material


func _terrain(center: Vector2) -> MeshInstance3D:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for iz in GRID + 1:
		for ix in GRID + 1:
			var x := center.x + _warp(ix * 2.0 / GRID - 1.0)
			var z := center.y + _warp(iz * 2.0 / GRID - 1.0)
			tool.set_color(_ground_color(x, z))
			tool.add_vertex(Vector3(x, MapLayout.height_at(x, z), z))
	for iz in GRID:
		for ix in GRID:
			var i := iz * (GRID + 1) + ix
			for index: int in [i, i + 1, i + GRID + 1, i + 1, i + GRID + 2, i + GRID + 1]:
				tool.add_index(index)
	tool.generate_normals()
	var instance := MeshInstance3D.new()
	instance.mesh = tool.commit()
	instance.material_override = _material(0.9, 0.95)
	return instance


## Fine cells near the camera, coarse ones far away.
func _warp(u: float) -> float:
	return signf(u) * pow(absf(u), 2.4) * 3000.0 + u * 90.0


func _ground_color(x: float, z: float) -> Color:
	if MapLayout.coast_distance(x, z) < 110.0:
		return Color(0.86, 0.76, 0.56).srgb_to_linear()
	if MapLayout.is_urban(x, z):
		return Color(0.62, 0.61, 0.58).srgb_to_linear()
	if MapLayout.region_at(x, z)["style"] == &"forest":
		return Color(0.38, 0.42, 0.24).srgb_to_linear()
	return Color(0.52, 0.58, 0.34).srgb_to_linear()


func _box(center: Vector3, size: Vector3, color: Color, windows: bool = false) -> void:
	var arrays := BoxMesh.new().get_mesh_arrays()
	var colors := PackedColorArray()
	colors.resize((arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size())
	colors.fill(color.srgb_to_linear())
	arrays[Mesh.ARRAY_COLOR] = colors
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.scale = size
	instance.position = center
	instance.material_override = _material(0.7, 0.85, windows)
	add_child(instance)


func _street(at: Vector3) -> void:
	var ground := MapLayout.height_at(at.x, at.z)
	var middle := Vector3(at.x, ground, at.z - 60.0)
	_box(middle + Vector3(0, 0.02, 0), Vector3(14, 0.06, 260), Color(0.36, 0.36, 0.38))
	for side: float in [-1.0, 1.0]:
		var walk := middle + Vector3(side * 9.5, 0.08, 0)
		_box(walk, Vector3(5, 0.2, 260), Color(0.72, 0.7, 0.66))
		for i in 11:
			_building(Vector3(at.x, ground, at.z + 40.0 - i * 21.0), side, i)
	for i in 5:
		var car := Vector3(at.x + 4.6, ground + 0.75, at.z - 14.0 - i * 13.0)
		_box(car, Vector3(1.8, 1.4, 4.2), Color.from_hsv(_rng.randf(), 0.7, 0.7))


func _building(at: Vector3, side: float, index: int) -> void:
	var height := _rng.randf_range(9.0, 46.0)
	var tint := Color.from_hsv(_rng.randf_range(0.02, 0.14), 0.25, _rng.randf_range(0.65, 0.92))
	var middle := at + Vector3(side * 21.0, height * 0.5, 0)
	_box(middle, Vector3(18, height, 19), tint, true)
	if index % 2 == 0:
		_lamp(at + Vector3(side * 7.6, 0, 0), side)
	if index % 3 == 1:
		_neon(at + Vector3(side * 11.7, 5.0, 0), side, _rng.randf())


func _lamp(at: Vector3, side: float) -> void:
	_box(at + Vector3(0, 3.4, 0), Vector3(0.14, 6.8, 0.14), Color(0.4, 0.4, 0.4))
	var lamp := SpotLight3D.new()
	lamp.position = at + Vector3(-side * 1.6, 6.8, 0)
	lamp.rotation_degrees.x = -90
	lamp.light_color = Color(1.0, 0.78, 0.5)
	lamp.light_energy = 9.0
	lamp.spot_range = 16.0
	lamp.spot_angle = 62.0
	lamp.visible = false
	lamp.add_to_group("test_lamps")
	add_child(lamp)


func _neon(at: Vector3, side: float, hue: float) -> void:
	var instance := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = Vector3(0.2, 1.1, 5.0)
	instance.mesh = mesh
	var material := StandardMaterial3D.new()
	material.emission_enabled = true
	material.emission = Color.from_hsv(hue, 0.85, 1.0)
	material.emission_energy_multiplier = 3.0
	instance.material_override = material
	instance.position = at
	add_child(instance)
	var glow := OmniLight3D.new()
	glow.light_color = Color.from_hsv(hue, 0.8, 1.0)
	glow.light_energy = 3.0
	glow.omni_range = 11.0
	glow.position = at + Vector3(-side, 0, 0)
	glow.add_to_group("test_lamps")
	add_child(glow)


func _trees(at: Vector3) -> void:
	for i in 90:
		var x := at.x + _rng.randf_range(-60, 110)
		var z := at.z + _rng.randf_range(-150, 25)
		if Vector2(x - at.x, z - at.z).length() < 6.0:
			continue
		var foot := Vector3(x, MapLayout.height_at(x, z), z)
		var height := _rng.randf_range(6, 13)
		var trunk := Vector3(0.5, height * 0.8, 0.5)
		_box(foot + Vector3(0, height * 0.4, 0), trunk, Color(0.46, 0.38, 0.3))
		for _k in 4:
			_leaves(foot + Vector3(0, height * 0.85, 0))


func _leaves(at: Vector3) -> void:
	var blob := MeshInstance3D.new()
	blob.mesh = SphereMesh.new()
	var spread := _rng.randf_range(3.0, 5.5)
	blob.scale = Vector3(spread, spread * 0.7, spread)
	blob.position = at + Vector3(_rng.randf() - 0.5, _rng.randf() - 0.5, _rng.randf() - 0.5) * 3.0
	blob.material_override = _leaf_material(0.12)
	add_child(blob)


func _leaf_material(spread: float) -> StandardMaterial3D:
	var leaf := StandardMaterial3D.new()
	leaf.albedo_color = Color(0.25, 0.42, 0.16).lightened(_rng.randf() * spread)
	leaf.roughness = 0.7
	leaf.cull_mode = BaseMaterial3D.CULL_DISABLED
	return leaf


func _palms(at: Vector3) -> void:
	for i in 14:
		var x := at.x - 160.0 + i * 24.0
		var z := 2205.0 + 6.0 * sin(i * 2.1)
		var foot := Vector3(x, MapLayout.height_at(x, z), z)
		_box(foot + Vector3(0, 4, 0), Vector3(0.35, 8.0, 0.35), Color(0.6, 0.52, 0.42))
		for k in 9:
			var frond := MeshInstance3D.new()
			var mesh := PrismMesh.new()
			mesh.size = Vector3(0.9, 3.4, 0.05)
			frond.mesh = mesh
			frond.material_override = _leaf_material(0.05)
			frond.position = foot + Vector3(0, 8, 0)
			frond.rotation = Vector3(1.75, k * TAU / 9.0, 0)
			frond.translate_object_local(Vector3(0, 1.7, 0))
			add_child(frond)


func _pier() -> void:
	for i in 24:
		var z := 2240.0 + i * 5.0
		_box(Vector3(-150.0, 2.2, z), Vector3(4.0, 0.25, 4.8), Color(0.66, 0.58, 0.5))
		for side: float in [-1.6, 1.6]:
			_box(Vector3(-150.0 + side, -1.0, z), Vector3(0.3, 6.5, 0.3), Color(0.55, 0.48, 0.4))
