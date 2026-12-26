class_name TileAttacher
extends RefCounted
## Main-thread half of streaming: turns a worker's arrays into nodes, cut
## into steps short enough to fit between frames.

## Near details fade out around this distance from the tile centre.
const NEAR_END: float = 235.0
const NEAR_FADE: float = 45.0
const SHAPES_PER_STEP: int = 90


## Steps to run in order; each takes well under a millisecond or two.
static func steps(output: TileOutput, root: Node3D) -> Array[Callable]:
	var result: Array[Callable] = []
	if output.level == BuildSink.Level.NEAR:
		_collision_steps(output, root, result)
	for surface: Array in output.surfaces:
		result.append(_add_mesh.bind(output, root, surface))
	return result


static func _add_mesh(output: TileOutput, root: Node3D, surface: Array) -> void:
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, surface[1], [], {}, MeshBatch.FORMAT)
	mesh.surface_set_material(0, WorldMaterials.by_name(surface[0]))
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	if not surface[2]:
		instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if output.level == BuildSink.Level.NEAR:
		instance.visibility_range_end = NEAR_END
		instance.visibility_range_end_margin = NEAR_FADE
		instance.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
	root.add_child(instance)


static func _collision_steps(output: TileOutput, root: Node3D, result: Array[Callable]) -> void:
	var body := StaticBody3D.new()
	body.collision_layer = Layers.WORLD
	body.collision_mask = 0
	body.name = "Solid"
	if not output.field.is_empty():
		result.append(_add_field.bind(output, body))
	if not output.faces.is_empty():
		result.append(_add_faces.bind(output, body))
	for i in range(0, output.boxes.size(), SHAPES_PER_STEP):
		result.append(_add_boxes.bind(output, body, i))
	for i in range(0, output.hulls.size(), 24):
		result.append(_add_hulls.bind(output, body, i))
	result.append(root.add_child.bind(body))


static func _add_field(output: TileOutput, body: StaticBody3D) -> void:
	var shape := HeightMapShape3D.new()
	shape.map_width = GroundGrid.SIDE
	shape.map_depth = GroundGrid.SIDE
	shape.map_data = output.field
	var origin := MapLayout.tile_origin(output.tile)
	var half := MapLayout.TILE * 0.5
	var at := Transform3D(
		Basis.from_scale(Vector3.ONE * GroundGrid.STEP),
		Vector3(origin.x + half, 0.0, origin.y + half)
	)
	_add_shape(body, shape, at)


static func _add_faces(output: TileOutput, body: StaticBody3D) -> void:
	var shape := ConcavePolygonShape3D.new()
	shape.set_faces(output.faces)
	_add_shape(body, shape, Transform3D.IDENTITY)


static func _add_boxes(output: TileOutput, body: StaticBody3D, from: int) -> void:
	for i in range(from, mini(from + SHAPES_PER_STEP, output.boxes.size())):
		var shape := BoxShape3D.new()
		shape.size = output.boxes[i][1]
		_add_shape(body, shape, output.boxes[i][0])


static func _add_hulls(output: TileOutput, body: StaticBody3D, from: int) -> void:
	for i in range(from, mini(from + 24, output.hulls.size())):
		var shape := ConvexPolygonShape3D.new()
		shape.points = output.hulls[i]
		_add_shape(body, shape, Transform3D.IDENTITY)


static func _add_shape(body: StaticBody3D, shape: Shape3D, at: Transform3D) -> void:
	var owner_id := body.create_shape_owner(body)
	body.shape_owner_add_shape(owner_id, shape)
	body.shape_owner_set_transform(owner_id, at)
