class_name ThrowArc
extends MultiMeshInstance3D
## Dotted preview of a throw, ending in a ring where it first touches.

var _ring: MeshInstance3D = MeshInstance3D.new()
var _material: StandardMaterial3D = StandardMaterial3D.new()


func _init() -> void:
	top_level = true
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_material.vertex_color_use_as_albedo = true
	_material.no_depth_test = false
	var dot := SphereMesh.new()
	dot.radius = 0.035
	dot.height = 0.07
	dot.radial_segments = 8
	dot.rings = 4
	dot.material = _material
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_colors = true
	multimesh.mesh = dot
	multimesh.instance_count = 40
	var ring := TorusMesh.new()
	ring.inner_radius = 0.26
	ring.outer_radius = 0.32
	ring.rings = 24
	ring.ring_segments = 6
	ring.material = _material
	_ring.mesh = ring
	_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_ring)


## Shows the path up to the first obstacle.
func draw(points: PackedVector3Array, tint: Color, thrower: CollisionObject3D) -> void:
	global_transform = Transform3D.IDENTITY
	var space := get_world_3d().direct_space_state
	var shown := 0
	_ring.visible = false
	for index in points.size():
		if index > 0:
			var query := PhysicsRayQueryParameters3D.create(
				points[index - 1], points[index], Layers.HITTABLE, [thrower.get_rid()]
			)
			var hit := space.intersect_ray(query)
			if not hit.is_empty():
				_place_ring(hit["position"], hit["normal"])
				break
		if shown < multimesh.instance_count:
			var fade := 1.0 - float(index) / float(points.size())
			multimesh.set_instance_transform(shown, Transform3D(Basis.IDENTITY, points[index]))
			multimesh.set_instance_color(shown, Color(tint, 0.25 + fade * 0.6))
			shown += 1
	multimesh.visible_instance_count = shown
	_material.albedo_color = Color(1.0, 1.0, 1.0, 0.9)


func _place_ring(at: Vector3, normal: Vector3) -> void:
	_ring.visible = true
	var up := normal.normalized()
	var side := up.cross(Vector3.FORWARD if absf(up.z) < 0.9 else Vector3.RIGHT).normalized()
	_ring.global_transform = Transform3D(Basis(side, up, side.cross(up)), at + up * 0.03)
