class_name PavingBuilder
extends RefCounted
## City block platforms: pavements with rounded corners and kerbs, the yards
## behind them, and the outer pavement where a street borders open land.

const KERB: float = 0.15
const RADIUS: float = 4.0
## Pavement pattern and tint by district.
const WALKS: Dictionary = {
	&"financial": [Mat.G_SLABS, Color("#D5D1C8")],
	&"midtown": [Mat.G_KNOTS, Color("#D9D4C9")],
	&"commercial": [Mat.G_KNOTS, Color("#E6DFD0")],
	&"beachfront": [Mat.G_TIDE, Color("#F2EEE4")],
	&"luxury": [Mat.G_PAVERS, Color("#E4D6BF")],
	&"residential": [Mat.G_POURED, Color("#D2CCBF")],
	&"workers": [Mat.G_POURED, Color("#C2B9A9")],
	&"industrial": [Mat.G_POURED, Color("#B4AFA5")],
	&"port": [Mat.G_POURED, Color("#BAB4A8")],
	&"fishing_town": [Mat.G_COBBLES, Color("#DDD5C4")],
	&"rural_town": [Mat.G_COBBLES, Color("#D8C8AC")],
	&"mountain_town": [Mat.G_COBBLES, Color("#C9C6BE")],
	&"park": [Mat.G_KNOTS, Color("#E4DDCD")],
}
const KERB_TINT := Color("#C8C3B8")


static func walk_of(style: StringName) -> Array:
	return WALKS.get(style, WALKS[&"midtown"])


## Raised platform of a block tile.
static func block(plan: TilePlan, sink: BuildSink) -> void:
	var y := plan.floor_level()
	var line := outline(plan)
	if sink.is_near:
		_block_collision(plan, sink, y)
		return
	var walk: Array = walk_of(plan.style)
	var batch := sink.surface(walk[1], walk[0])
	var outer := plan.outer
	var inner := plan.inner
	var level := Transform3D(Basis.IDENTITY, Vector3(0.0, y, 0.0))
	# Straight pavement strips between the corner squares.
	for side in 4:
		if plan.walk[side] <= 0.0:
			continue
		var x0 := (
			inner.position.x if side % 2 == 0 else (outer.position.x if side == 3 else inner.end.x)
		)
		var x1 := inner.end.x if side % 2 == 0 else (inner.position.x if side == 3 else outer.end.x)
		var z0 := (
			inner.position.y if side % 2 == 1 else (outer.position.y if side == 0 else inner.end.y)
		)
		var z1 := inner.end.y if side % 2 == 1 else (inner.position.y if side == 0 else outer.end.y)
		ShapeKit.floor_rect(batch, level, x0, x1, z0, z1, 0.0)
	for corner in 4:
		_corner(batch, plan, corner, y)
	_kerb(sink, plan, line, y)
	for plot: Array in plan.plots:
		var area: Rect2 = plot[0]
		ShapeKit.floor_rect(
			sink.surface(plot[2], plot[1]),
			level,
			area.position.x,
			area.end.x,
			area.position.y,
			area.end.y,
			plot[3]
		)


## Pavement strips along the streets of an open tile (city edge, park, hill).
static func strips(plan: TilePlan, sink: BuildSink) -> void:
	if not plan.has_street():
		return
	var y := plan.floor_level()
	var walk: Array = walk_of(_street_style(plan))
	for side in 4:
		if plan.sides[side] == null:
			continue
		var frame := plan.side_frame(plan.outer, side)
		var length := plan.outer.size.x if side % 2 == 0 else plan.outer.size.y
		var from := -length * 0.5 + _strip_gap(plan, side, _left(side))
		var to := length * 0.5 - _strip_gap(plan, side, _right(side))
		var width := plan.walk[side]
		if sink.is_near:
			sink.block_span(frame, Vector3(from, -0.6, -width), Vector3(to, 0.0, 0.0))
			sink.ramp(frame, Vector3(from, -0.6, 0.0), Vector3(to, 0.0, 0.22))
			continue
		var batch := sink.surface(walk[1], walk[0])
		ShapeKit.floor_rect(batch, frame, from, to, -width, 0.0, 0.0)
		var stone := sink.surface(KERB_TINT, Mat.G_SLABS, Mat.S_KERB)
		ShapeKit.floor_rect(stone, frame, from, to, -0.3, 0.0, 0.01)
		ShapeKit.panel(stone, frame, from, to, -KERB - 0.05, 0.01, 0.0)
		var back := frame.rotated_local(Vector3.UP, PI).translated_local(Vector3(0.0, 0.0, width))
		ShapeKit.panel(stone, back, -to, -from, -0.5, 0.0, 0.0)
		for x: float in [from, to]:
			var turn := frame.translated_local(Vector3(x, 0.0, 0.0)).rotated_local(
				Vector3.UP, -PI * 0.5 if x == from else PI * 0.5
			)
			var a := 0.0 if x == from else -width
			ShapeKit.panel(stone, turn, a, a + width, -0.5, 0.0, 0.0)


## Kerb line of the block, clockwise seen from above, with rounded corners.
static func outline(plan: TilePlan) -> PackedVector2Array:
	var rect := plan.outer
	var points := PackedVector2Array()
	# Corners: north-east, south-east, south-west, north-west.
	var corners := [
		Vector2(rect.end.x, rect.position.y),
		rect.end,
		Vector2(rect.position.x, rect.end.y),
		rect.position
	]
	for corner in 4:
		var at: Vector2 = corners[corner]
		if not _is_rounded(plan, corner):
			points.append(at)
			continue
		var inward := Vector2(-1.0 if corner < 2 else 1.0, 1.0 if corner in [0, 3] else -1.0)
		var middle := at + inward * RADIUS
		var start := -PI * 0.5 + corner * PI * 0.5
		for i in 6:
			points.append(middle + Vector2.from_angle(start + PI * 0.5 * i / 5.0) * RADIUS)
	return points


static func _is_rounded(plan: TilePlan, corner: int) -> bool:
	return plan.sides[corner] != null and plan.sides[(corner + 1) % 4] != null


## Corner square of the pavement with its rounded edge.
static func _corner(batch: MeshBatch, plan: TilePlan, corner: int, y: float) -> void:
	if not _is_rounded(plan, corner):
		return
	var outer := plan.outer
	var inner := plan.inner
	var middle := [
		Vector2(inner.end.x, inner.position.y),
		inner.end,
		Vector2(inner.position.x, inner.end.y),
		inner.position
	]
	var pivot: Vector2 = middle[corner]
	var fan := PackedVector2Array([pivot])
	var tips := [
		[Vector2(inner.end.x, outer.position.y), Vector2(outer.end.x, inner.position.y)],
		[Vector2(outer.end.x, inner.end.y), Vector2(inner.end.x, outer.end.y)],
		[Vector2(inner.position.x, outer.end.y), Vector2(outer.position.x, inner.end.y)],
		[Vector2(outer.position.x, inner.position.y), Vector2(inner.position.x, outer.position.y)]
	]
	fan.append(tips[corner][0])
	var inward := Vector2(-1.0 if corner < 2 else 1.0, 1.0 if corner in [0, 3] else -1.0)
	var corners := [
		Vector2(outer.end.x, outer.position.y),
		outer.end,
		Vector2(outer.position.x, outer.end.y),
		outer.position
	]
	var centre: Vector2 = (corners[corner] as Vector2) + inward * RADIUS
	for i in 6:
		fan.append(
			centre + Vector2.from_angle(-PI * 0.5 + corner * PI * 0.5 + PI * 0.5 * i / 5.0) * RADIUS
		)
	fan.append(tips[corner][1])
	_fan(batch, fan, y)


## Triangle fan facing up; points run clockwise seen from above.
static func _fan(batch: MeshBatch, points: PackedVector2Array, y: float) -> void:
	var pivot := points[0]
	for i in range(1, points.size() - 1, 2):
		var a := points[i]
		var b := points[i + 1]
		var c := points[mini(i + 2, points.size() - 1)]
		batch.quad_n(
			Vector3(pivot.x, y, pivot.y),
			Vector3(c.x, y, c.y),
			Vector3(b.x, y, b.y),
			Vector3(a.x, y, a.y),
			Vector3.UP,
			Vector2(pivot.x, -pivot.y),
			Vector2(c.x, -c.y),
			Vector2(b.x, -b.y),
			Vector2(a.x, -a.y)
		)


## Kerb stones: a vertical face and a lighter top edge along every street.
static func _kerb(sink: BuildSink, plan: TilePlan, line: PackedVector2Array, y: float) -> void:
	var stone := sink.surface(KERB_TINT, Mat.G_SLABS, Mat.S_KERB)
	var middle := plan.outer.get_center()
	var count := line.size()
	for i in count:
		var a := line[i]
		var b := line[(i + 1) % count]
		if _is_open_edge(plan, a, b):
			continue
		var along := (b - a).normalized()
		var inward := Vector2(-along.y, along.x)
		if inward.dot(middle - a) < 0.0:
			inward = -inward
		var ia := a + inward * 0.3
		var ib := b + inward * 0.3
		var top := y + 0.01
		var low := y - KERB - 0.05
		stone.rect(
			Vector3(b.x, low, b.y),
			Vector3(a.x, low, a.y),
			Vector3(a.x, top, a.y),
			Vector3(b.x, top, b.y)
		)
		stone.rect(
			Vector3(b.x, top, b.y),
			Vector3(a.x, top, a.y),
			Vector3(ia.x, top, ia.y),
			Vector3(ib.x, top, ib.y)
		)


## True for the stretch of outline where the block simply continues.
static func _is_open_edge(plan: TilePlan, a: Vector2, b: Vector2) -> bool:
	var rect := plan.outer
	if absf(a.y - b.y) < 0.01:
		if absf(a.y - rect.position.y) < 0.01:
			return plan.sides[0] == null
		if absf(a.y - rect.end.y) < 0.01:
			return plan.sides[2] == null
	if absf(a.x - b.x) < 0.01:
		if absf(a.x - rect.end.x) < 0.01:
			return plan.sides[1] == null
		if absf(a.x - rect.position.x) < 0.01:
			return plan.sides[3] == null
	return false


## Street bed over the whole tile plus the platform with sloped edges, so
## wheels and feet climb the kerb.
static func _block_collision(plan: TilePlan, sink: BuildSink, y: float) -> void:
	var middle := plan.center()
	var bed := Transform3D(Basis.IDENTITY, Vector3(middle.x, plan.level - 4.0, middle.y))
	sink.block(bed, Vector3(MapLayout.TILE, 4.0, MapLayout.TILE))
	var outer := plan.outer
	var trims := PackedFloat32Array([0.0, 0.0])
	for corner in 4:
		if _is_rounded(plan, corner):
			trims[0 if corner in [0, 3] else 1] = RADIUS
			_corner_collision(plan, sink, corner, y)
	# A long box between the rounded rows, and one box in front of each row.
	var base := Transform3D(Basis.IDENTITY, Vector3(0.0, y, 0.0))
	var z0 := outer.position.y + trims[0]
	var z1 := outer.end.y - trims[1]
	sink.block_span(base, Vector3(outer.position.x, -0.6, z0), Vector3(outer.end.x, 0.0, z1))
	for row in 2:
		if trims[row] <= 0.0:
			continue
		var left := RADIUS if _is_rounded(plan, 3 if row == 0 else 2) else 0.0
		var right := RADIUS if _is_rounded(plan, 0 if row == 0 else 1) else 0.0
		var from := outer.position.y if row == 0 else z1
		sink.block_span(
			base,
			Vector3(outer.position.x + left, -0.6, from),
			Vector3(outer.end.x - right, 0.0, from + RADIUS)
		)
	for side in 4:
		if plan.sides[side] == null:
			continue
		var frame := plan.side_frame(outer, side)
		var half := (outer.size.x if side % 2 == 0 else outer.size.y) * 0.5
		var low := -half + (RADIUS if _is_rounded(plan, side) else 0.0)
		var high := half - (RADIUS if _is_rounded(plan, (side + 3) % 4) else 0.0)
		sink.ramp(frame, Vector3(low, -0.6, 0.0), Vector3(high, 0.0, 0.55))


## Quarter round of the platform with the same sloped edge.
static func _corner_collision(plan: TilePlan, sink: BuildSink, corner: int, y: float) -> void:
	var rect := plan.outer
	var corners := [
		Vector2(rect.end.x, rect.position.y),
		rect.end,
		Vector2(rect.position.x, rect.end.y),
		rect.position
	]
	var inward := Vector2(-1.0 if corner < 2 else 1.0, 1.0 if corner in [0, 3] else -1.0)
	var middle: Vector2 = (corners[corner] as Vector2) + inward * RADIUS
	var points := PackedVector3Array(
		[Vector3(middle.x, y, middle.y), Vector3(middle.x, y - 0.6, middle.y)]
	)
	for i in 6:
		var away := Vector2.from_angle(-PI * 0.5 + corner * PI * 0.5 + PI * 0.5 * i / 5.0)
		var top := middle + away * RADIUS
		var low := middle + away * (RADIUS + 0.55)
		points.append(Vector3(top.x, y, top.y))
		points.append(Vector3(low.x, y - 0.6, low.y))
	sink.hulls.append(points)


## Clear space a pavement strip leaves at one end, where a highway leaves the
## city through this corner.
static func _strip_gap(plan: TilePlan, side: int, towards: int) -> float:
	if plan.sides[towards] != null:
		return 0.0
	var edge: RoadEdge = plan.sides[side]
	var tip := plan.side_frame(plan.outer, side).basis.x
	if towards == _left(side):
		tip = -tip
	var graph := MapLayout.roads()
	var node := edge.a if edge.direction(0.0).dot(tip) < 0.0 else edge.b
	for id in graph.adjacency[node]:
		var other := graph.edges[id]
		if not RoadIndex.is_grid(other):
			return other.width * 0.5 + 1.5
	return 0.0


static func _right(side: int) -> int:
	return (side + 3) % 4


static func _left(side: int) -> int:
	return (side + 1) % 4


## District on the other side of the street (open tiles have none).
static func _street_style(plan: TilePlan) -> StringName:
	if plan.superblock != &"":
		return &"park"
	var middle := plan.center()
	for side in 4:
		if plan.sides[side] != null:
			var beyond := (
				middle + Vector2(TilePlan.SIDE_FACING[side].x, TilePlan.SIDE_FACING[side].z) * 128.0
			)
			return MapLayout.region_at(beyond.x, beyond.y)["style"]
	return plan.style
