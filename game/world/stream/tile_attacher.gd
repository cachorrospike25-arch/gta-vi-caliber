class_name TileAttacher
extends RefCounted
## Main-thread half of streaming: turns a worker's arrays into nodes, cut
## into steps short enough to fit between frames.

## Near details fade out around this distance from the tile centre.
const NEAR_END: float = 235.0
const NEAR_FADE: float = 45.0
const SHAPES_PER_STEP: int = 90
## Half the diagonal of a tile: instances may be this far from its centre.
const TILE_REACH: float = 92.0


## Steps to run in order; each takes well under a millisecond or two.
static func steps(output: TileOutput, root: Node3D) -> Array[Callable]:
	var result: Array[Callable] = []
	if output.level == BuildSink.Level.NEAR:
		_collision_steps(output, root, result)
	for surface: Array in output.surfaces:
		result.append(_add_mesh.bind(output, root, surface))
	for name: StringName in output.props:
		for index in PropLibrary.kind(name).lods.size():
			result.append(_add_instances.bind(output, root, name, index))
	for i in range(0, output.loose.size(), 6):
		result.append(_add_loose.bind(output, root, i))
	if not output.extras.is_empty():
		result.append(_add_extras.bind(output, root))
	return result


## All instances of one prop in the tile, at one level of detail.
static func _add_instances(output: TileOutput, root: Node3D, name: StringName, index: int) -> void:
	var lod: Array = PropLibrary.kind(name).lods[index]
	var bands: Vector4 = lod[1]
	var data: PackedFloat32Array = output.props[name]
	var mesh: ArrayMesh = lod[0]
	var multi := MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.use_colors = true
	multi.use_custom_data = true
	multi.mesh = mesh
	@warning_ignore("integer_division")
	multi.instance_count = data.size() / 20
	multi.buffer = data
	var node := MultiMeshInstance3D.new()
	node.multimesh = multi
	var origin := MapLayout.tile_origin(output.tile)
	var span: Vector2 = output.spans[name]
	var tall := mesh.get_aabb().end.y * 1.4 + 1.0
	node.custom_aabb = AABB(
		Vector3(origin.x - 4.0, span.x - 1.5, origin.y - 4.0),
		Vector3(MapLayout.TILE + 8.0, span.y - span.x + tall + 1.5, MapLayout.TILE + 8.0)
	)
	if bands.x > 0.0:
		node.visibility_range_begin = maxf(bands.x - TILE_REACH, 0.0)
	if bands.w < 2000.0:
		node.visibility_range_end = bands.w + TILE_REACH
	if not lod[2]:
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(node)


## Bins, cones, mailboxes: asleep until something runs into them.
static func _add_loose(output: TileOutput, root: Node3D, from: int) -> void:
	for i in range(from, mini(from + 6, output.loose.size())):
		var kind := PropLibrary.kind(output.loose[i][0])
		var body := RigidBody3D.new()
		body.collision_layer = Layers.PROP
		body.collision_mask = Layers.SOLID | Layers.PLAYER
		body.mass = kind.mass
		body.sleeping = true
		body.continuous_cd = false
		var shape := BoxShape3D.new()
		shape.size = kind.solid
		var holder := CollisionShape3D.new()
		holder.shape = shape
		holder.position.y = kind.solid.y * 0.5
		body.add_child(holder)
		var view := MeshInstance3D.new()
		view.mesh = kind.lods[0][0]
		view.visibility_range_end = (kind.lods[0][1] as Vector4).w
		body.add_child(view)
		body.transform = (output.loose[i][1] as Transform3D).orthonormalized()
		root.add_child(body)


static func _add_extras(output: TileOutput, root: Node3D) -> void:
	for extra: Array in output.extras:
		if extra[0] == &"slot":
			var marker := Marker3D.new()
			marker.transform = extra[3]
			marker.set_meta(&"poi_id", extra[1])
			marker.set_meta(&"slot", extra[2])
			root.add_child(marker)
			marker.add_to_group("poi_slots")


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
