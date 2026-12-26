class_name QuayBuilder
extends RefCounted
## The port platform over the water: deck, walls, containers, bollards.

const DECK: float = 5.0
const DEPTH: float = 15.0


static func build(plan: TilePlan, sink: BuildSink) -> void:
	var quay := MapLayout.QUAY_RECT
	var tile := MapLayout.tile_rect(plan.tile)
	var area := tile.intersection(quay)
	if plan.sides[0] != null:
		# The street along the shore keeps its own pavement line.
		area = Rect2(
			area.position + Vector2(0.0, plan.half[0]), area.size - Vector2(0.0, plan.half[0])
		)
	var middle := area.get_center()
	var frame := Transform3D(Basis.IDENTITY, Vector3(middle.x, DECK, middle.y))
	if sink.is_near:
		sink.block(
			frame.translated_local(Vector3(0.0, -DEPTH, 0.0)),
			Vector3(area.size.x, DEPTH, area.size.y)
		)
	else:
		var deck := sink.surface(Color("#C2BDB2"), Mat.G_POURED)
		ShapeKit.floor_rect(
			deck,
			frame,
			-area.size.x * 0.5,
			area.size.x * 0.5,
			-area.size.y * 0.5,
			area.size.y * 0.5,
			0.0
		)
		_walls(plan, sink, area, quay)
	_containers(plan, sink, area)


static func _walls(plan: TilePlan, sink: BuildSink, area: Rect2, quay: Rect2) -> void:
	var y := Vector3(0.0, DECK, 0.0)
	for side in 4:
		var on_edge: bool = [
			false,
			area.end.x > quay.end.x - 0.5,
			area.end.y > quay.end.y - 0.5,
			area.position.x < quay.position.x + 0.5
		][side]
		if not on_edge:
			continue
		var frame := plan.side_frame(area, side)
		frame.origin.y = y.y
		var half := (area.size.x if side % 2 == 0 else area.size.y) * 0.5
		var wall := sink.paint(Color("#A7A297"), Mat.CONCRETE)
		ShapeKit.panel(wall, frame, -half, half, -DEPTH, 0.0, 0.0)
		ShapeKit.span(
			wall, frame, Vector3(-half, -0.9, 0.0), Vector3(half, 0.0, 0.5), DetailKit.OPEN_SIDES
		)
		if sink.is_far:
			continue
		var stripe := sink.surface(Color("#C9C9CC"), Mat.G_POURED, Mat.S_STRIPES)
		ShapeKit.floor_rect(stripe, frame, -half, half, -0.8, -0.2, 0.02)
		for i in int(half * 2.0 / 8.0):
			var x := -half + 4.0 + i * 8.0
			var rubber := sink.paint(Color("#26282A"), Mat.PAINT, 200)
			ShapeKit.span(
				rubber,
				frame,
				Vector3(x - 0.5, -4.2, 0.0),
				Vector3(x + 0.5, -1.0, 0.75),
				DetailKit.OPEN_SIDES
			)
			if i % 3 == 1:
				var iron := sink.paint(Color("#33383B"), Mat.METAL, 120, 130)
				var post := frame.translated_local(Vector3(x, 0.0, -0.9))
				ShapeKit.lathe(
					iron,
					post,
					PackedVector2Array(
						[
							Vector2(0.34, 0.0),
							Vector2(0.24, 0.12),
							Vector2(0.22, 0.5),
							Vector2(0.4, 0.62),
							Vector2(0.3, 0.75),
							Vector2(0.02, 0.78)
						]
					),
					10
				)


## Rows of stacked containers with driving lanes between them.
static func _containers(plan: TilePlan, sink: BuildSink, area: Rect2) -> void:
	if plan.origin.y < 2100.0 or area.size.y < 60.0:
		return
	var random := RandomNumberGenerator.new()
	random.seed = MapLayout.tile_seed(plan.tile)
	for row in 4:
		for column in 7:
			if random.randf() < 0.18:
				continue
			var at := Transform3D(
				Basis.IDENTITY,
				Vector3(
					area.position.x + 14.0 + column * 14.0 + (row % 2) * 2.0,
					DECK,
					area.position.y + 14.0 + row * 15.0
				)
			)
			Industry.container_stack(sink, at, random.randi_range(1, 4), random)
			Industry.container_stack(
				sink, at.translated_local(Vector3(0.0, 0.0, 2.6)), random.randi_range(1, 4), random
			)
