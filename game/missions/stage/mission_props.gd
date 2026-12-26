class_name MissionProps
extends RefCounted
## Builds the small things missions use from primitive parts, merged into one
## mesh per model and cached. Models are data in MissionPropModels.

const MATERIALS: Dictionary = {
	"steel": {"color": "5B6B77", "metal": 0.75, "rough": 0.42},
	"dark": {"color": "23292E", "metal": 0.2, "rough": 0.7},
	"rust": {"color": "9A4A28", "metal": 0.35, "rough": 0.85},
	"ivory": {"color": "E9E1D0", "metal": 0.0, "rough": 0.7},
	"wood": {"color": "9A6B3F", "metal": 0.0, "rough": 0.85},
	"plank": {"color": "6E4A2C", "metal": 0.0, "rough": 0.9},
	"canvas": {"color": "8C8062", "metal": 0.0, "rough": 0.95},
	"rubber": {"color": "1B1D1F", "metal": 0.0, "rough": 0.9},
	"brass": {"color": "B98A3A", "metal": 0.9, "rough": 0.35},
	"red": {"color": "B23A2E", "metal": 0.0, "rough": 0.55},
	"orange": {"color": "D9722E", "metal": 0.0, "rough": 0.55},
	"yellow": {"color": "D9A72E", "metal": 0.0, "rough": 0.55},
	"teal": {"color": "3FA7A0", "metal": 0.0, "rough": 0.55},
	"blue": {"color": "2F5F8A", "metal": 0.0, "rough": 0.55},
	"green": {"color": "4B7A45", "metal": 0.0, "rough": 0.85},
	"paper": {"color": "EFE8D4", "metal": 0.0, "rough": 0.9},
	"leather": {"color": "5A3A26", "metal": 0.0, "rough": 0.6},
	"glass": {"color": "BFE3E6", "metal": 0.1, "rough": 0.08},
	"lamp": {"color": "FFD58A", "metal": 0.0, "rough": 0.5, "glow": 2.5},
	"alert": {"color": "FF5A3C", "metal": 0.0, "rough": 0.5, "glow": 3.0},
}

static var _meshes: Dictionary = {}
static var _materials: Dictionary = {}


static func has(model: StringName) -> bool:
	return MissionPropModels.PARTS.has(model)


static func build(model: StringName) -> Node3D:
	var root := Node3D.new()
	root.name = String(model)
	var parts: Array = MissionPropModels.PARTS.get(model, MissionPropModels.PARTS[&"crate"])
	var body := MeshInstance3D.new()
	body.mesh = mesh_of(model)
	body.visibility_range_end = 160.0
	root.add_child(body)
	if model in MissionPropModels.SOLID:
		root.add_child(_collision(body.mesh.get_aabb()))
	if parts.is_empty():
		push_warning("empty prop: %s" % model)
	return root


static func mesh_of(model: StringName) -> ArrayMesh:
	if _meshes.has(model):
		return _meshes[model]
	var tools: Dictionary = {}
	for part: Array in MissionPropModels.PARTS.get(model, MissionPropModels.PARTS[&"crate"]):
		var material: String = part[1]
		if not tools.has(material):
			var tool := SurfaceTool.new()
			tool.begin(Mesh.PRIMITIVE_TRIANGLES)
			tools[material] = tool
		var turn: Array = part[4] if part.size() > 4 else [0, 0, 0]
		var basis := Basis.from_euler(
			Vector3(deg_to_rad(turn[0]), deg_to_rad(turn[1]), deg_to_rad(turn[2]))
		)
		var at := Vector3(part[3][0], part[3][1], part[3][2])
		(tools[material] as SurfaceTool).append_from(
			_shape(part[0], part[2]), 0, Transform3D(basis, at)
		)
	var mesh := ArrayMesh.new()
	for name: String in tools:
		(tools[name] as SurfaceTool).commit(mesh)
		mesh.surface_set_material(mesh.get_surface_count() - 1, material_of(name))
	_meshes[model] = mesh
	return mesh


static func material_of(name: String) -> StandardMaterial3D:
	if not _materials.has(name):
		var spec: Dictionary = MATERIALS[name]
		var material := StandardMaterial3D.new()
		material.albedo_color = Color(spec["color"])
		material.metallic = spec["metal"]
		material.roughness = spec["rough"]
		if spec.has("glow"):
			material.emission_enabled = true
			material.emission = Color(spec["color"])
			material.emission_energy_multiplier = spec["glow"]
		_materials[name] = material
	return _materials[name]


static func _shape(kind: String, size: Array) -> PrimitiveMesh:
	match kind:
		"cyl":
			var cylinder := CylinderMesh.new()
			cylinder.bottom_radius = size[0]
			cylinder.top_radius = size[2] if size.size() > 2 else size[0]
			cylinder.height = size[1]
			cylinder.radial_segments = 20
			cylinder.rings = 0
			return cylinder
		"ball":
			var ball := SphereMesh.new()
			ball.radius = size[0]
			ball.height = size[0] * 2.0 * (size[1] if size.size() > 1 else 1.0)
			ball.radial_segments = 20
			ball.rings = 10
			return ball
		"ring":
			var ring := TorusMesh.new()
			ring.inner_radius = size[0]
			ring.outer_radius = size[1]
			ring.rings = 24
			ring.ring_segments = 10
			return ring
		"wedge":
			var wedge := PrismMesh.new()
			wedge.size = Vector3(size[0], size[1], size[2])
			return wedge
	var box := BoxMesh.new()
	box.size = Vector3(size[0], size[1], size[2])
	return box


static func _collision(bounds: AABB) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.collision_layer = Layers.PROP
	body.collision_mask = 0
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = bounds.size.max(Vector3.ONE * 0.1)
	shape.shape = box
	shape.position = bounds.get_center()
	body.add_child(shape)
	return body
