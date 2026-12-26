class_name RoadwayBuilder
extends RefCounted
## Asphalt: straight town streets with their medians, crossings, and the
## winding roads outside, with verges, guard rails and their own collision.

const KINDS: Dictionary = {
	&"avenue": Mat.S_AVENUE,
	&"street": Mat.S_STREET,
	&"highway": Mat.S_HIGHWAY,
	&"road": Mat.S_ROAD,
	&"dirt": Mat.S_DIRT,
}
const LAYERS: Dictionary = {
	&"avenue": Mat.G_ASPHALT,
	&"street": Mat.G_ASPHALT,
	&"highway": Mat.G_ASPHALT,
	&"road": Mat.G_ASPHALT_OLD,
	&"dirt": Mat.G_DIRT,
}
const ASPHALT := Color("#C9C9CC")
## Winding roads sit this much above their nominal height.
const LIFT: float = 0.02
const VERGE: float = 2.2


static func build(tile: Vector2i, sink: BuildSink) -> void:
	for edge: RoadEdge in RoadIndex.owned_edges(tile):
		_street(edge, sink)
	for node: int in RoadIndex.junctions(tile):
		_junction(node, sink)
	for piece: Array in RoadIndex.strips(tile):
		_strip(piece, sink)


## Straight street on the tile grid, from crossing to crossing.
static func _street(edge: RoadEdge, sink: BuildSink) -> void:
	var from := RoadIndex.trim(edge, edge.a)
	var to := edge.length - RoadIndex.trim(edge, edge.b)
	var graph := MapLayout.roads()
	var cross_a := from > 0.0 and RoadIndex.has_crosswalk(edge.a)
	var cross_b := to < edge.length and RoadIndex.has_crosswalk(edge.b)
	if edge.type == &"avenue":
		_median(edge, sink, from, to, cross_a, cross_b)
	if not sink.is_base:
		return
	var flags := 16
	flags |= int(cross_a) | int(cross_b) << 1
	flags |= int(cross_a and graph.has_signals(edge.a)) << 2
	flags |= int(cross_b and graph.has_signals(edge.b)) << 3
	if edge.type == &"street" and _has_parking(edge):
		flags |= 32
	var batch := sink.surface(ASPHALT, LAYERS[edge.type], KINDS[edge.type], flags)
	batch.code_d = int(edge.width * 4.0)
	var along := edge.direction(0.0)
	var right := along.cross(Vector3.UP) * edge.width * 0.5
	_road_quad(batch, edge, edge.sample(from), edge.sample(to), right, right, from, to)


static func _has_parking(edge: RoadEdge) -> bool:
	var middle := edge.sample(edge.length * 0.5)
	var style: StringName = MapLayout.region_at(middle.x, middle.z)["style"]
	return (
		style
		in [&"midtown", &"commercial", &"residential", &"workers", &"beachfront", &"financial"]
	)


## Road surface between two cross-sections. UV2 holds the distance to both
## ends of the roadway for the painted markings.
static func _road_quad(
	batch: MeshBatch,
	edge: RoadEdge,
	a: Vector3,
	b: Vector3,
	right_a: Vector3,
	right_b: Vector3,
	from: float,
	to: float
) -> void:
	var half := edge.width * 0.5
	var start := RoadIndex.trim(edge, edge.a)
	var end := edge.length - RoadIndex.trim(edge, edge.b)
	batch.quad(
		a - right_a,
		a + right_a,
		b + right_b,
		b - right_b,
		Vector2(-half, from),
		Vector2(half, from),
		Vector2(half, to),
		Vector2(-half, to)
	)
	if batch.with_uv2:
		var at := batch.uvs2.size() - 4
		batch.uvs2[at] = Vector2(from - start, end - from)
		batch.uvs2[at + 1] = batch.uvs2[at]
		batch.uvs2[at + 2] = Vector2(to - start, end - to)
		batch.uvs2[at + 3] = batch.uvs2[at + 2]


## Raised strip in the middle of avenues, planted, open at the crossings.
static func _median(
	edge: RoadEdge, sink: BuildSink, from: float, to: float, cross_a: bool, cross_b: bool
) -> void:
	var a := from + (9.2 if cross_a else 0.0)
	var b := to - (9.2 if cross_b else 0.0)
	if b - a < 6.0:
		return
	var middle := edge.sample((a + b) * 0.5)
	var frame := ShapeKit.frame(middle, edge.direction(0.0))
	var length := b - a
	var size := Vector3(1.2, 0.18, length)
	sink.block(frame, size)
	if not sink.is_base:
		return
	var stone := sink.surface(PavingBuilder.KERB_TINT, Mat.G_SLABS, Mat.S_KERB)
	ShapeKit.box(stone, frame, size)
	var soil := sink.surface(Color.WHITE, Mat.G_GRASS)
	ShapeKit.floor_rect(soil, frame, -0.42, 0.42, -length * 0.5 + 0.8, length * 0.5 - 0.8, 0.19)
	if sink.is_far:
		return
	var count := int(length / 16.0)
	var random := RandomNumberGenerator.new()
	random.seed = edge.id * 977
	var style: StringName = MapLayout.region_at(middle.x, middle.z)["style"]
	var kind: StringName = Gardens.TREES.get(style, [&"palm_royal"])[0]
	for i in count:
		var at := frame.translated_local(
			Vector3(0.0, 0.18, -length * 0.5 + length * (i + 0.5) / count)
		)
		if i % 2 == 0:
			Gardens.plant(sink, at, kind if kind.begins_with("palm") else &"palm_royal", random)
		else:
			sink.prop(&"shrub", at)


## Crossing of town streets: the box between the kerbs and its corners.
static func _junction(node: int, sink: BuildSink) -> void:
	if not sink.is_base:
		return
	var graph := MapLayout.roads()
	var at := graph.nodes[node]
	var on_grid := false
	for id in graph.adjacency[node]:
		on_grid = on_grid or RoadIndex.is_grid(graph.edges[id])
	var level := Transform3D(Basis.IDENTITY, at)
	if not on_grid:
		_loose_end(node, sink)
		return
	var half := RoadIndex.crossing(node)
	if half.x <= 0.0 or half.y <= 0.0:
		return
	var batch := sink.surface(ASPHALT, Mat.G_ASPHALT, Mat.S_JUNCTION)
	ShapeKit.floor_rect(batch, level, -half.x, half.x, -half.y, half.y, 0.0)
	var r := PavingBuilder.RADIUS
	for side in 4:
		var next := (side + 1) % 4
		if RoadIndex.arm(node, side) == null or RoadIndex.arm(node, next) == null:
			continue
		var sx := 1.0 if side < 2 else -1.0
		var sz := 1.0 if side in [1, 2] else -1.0
		var x0 := half.x * sx if sx > 0.0 else -half.x - r
		var z0 := half.y * sz if sz > 0.0 else -half.y - r
		ShapeKit.floor_rect(batch, level, x0, x0 + r, z0, z0 + r, 0.0)


## Where winding roads meet outside the grid: a round patch over the seams.
static func _loose_end(node: int, sink: BuildSink) -> void:
	var graph := MapLayout.roads()
	if graph.adjacency[node].size() < 2:
		return
	var type := graph.edges[graph.adjacency[node][0]].type
	for id in graph.adjacency[node]:
		if graph.edges[id].type != &"dirt":
			type = graph.edges[id].type
	var batch := sink.surface(ASPHALT, LAYERS[type], Mat.S_JUNCTION)
	var frame := Transform3D(Basis.IDENTITY, graph.nodes[node] + Vector3.UP * (LIFT + 0.015))
	ShapeKit.disc(batch, frame, graph.junction_radius(node) * 1.12, 20)


## One piece of a winding road: surface, verges and rails.
static func _strip(piece: Array, sink: BuildSink) -> void:
	var edge := MapLayout.roads().edges[piece[0]]
	var points := RoadIndex.line(edge)
	var i: int = piece[1]
	var before := 0.0
	for k in i:
		before += points[k].distance_to(points[k + 1])
	var length := points[i].distance_to(points[i + 1])
	var from: float = before + length * piece[2]
	var to: float = before + length * piece[3]
	from = maxf(from, RoadIndex.trim(edge, edge.a))
	to = minf(to, edge.length - RoadIndex.trim(edge, edge.b))
	if to - from < 0.05:
		return
	var ta := (from - before) / length
	var tb := (to - before) / length
	var right_a := _lateral(points, i).lerp(_lateral(points, i + 1), ta) * edge.width * 0.5
	var right_b := _lateral(points, i).lerp(_lateral(points, i + 1), tb) * edge.width * 0.5
	var lift := Vector3.UP * LIFT
	var a := points[i].lerp(points[i + 1], ta) + lift
	var b := points[i].lerp(points[i + 1], tb) + lift
	if sink.is_near:
		_strip_collision(sink, a, b, right_a, right_b)
		if edge.type in [&"highway", &"road"] and from > 18.0 and to < edge.length - 18.0:
			RoadFurniture.rails(sink, edge, a, b, right_a, right_b)
		return
	var flags := 0
	if edge.type == &"road" and (edge.id + i) % 5 == 0:
		flags = 64
	var batch := sink.surface(ASPHALT, LAYERS[edge.type], KINDS[edge.type], flags)
	batch.code_d = int(edge.width * 4.0)
	_road_quad(batch, edge, a, b, right_a, right_b, from, to)
	if edge.type == &"street":
		_loop_pavement(sink, edge, a, b, right_a)
		return
	var stony := edge.type != &"dirt"
	var verge := sink.surface(
		Color("#CFC4AE") if stony else Color("#D9CDB2"), Mat.G_GRAVEL if stony else Mat.G_DIRT
	)
	for side: float in [1.0, -1.0]:
		var edge_a := a + right_a * side
		var edge_b := b + right_b * side
		var out_a := right_a.normalized() * side * VERGE + Vector3.DOWN * 0.38
		var out_b := right_b.normalized() * side * VERGE + Vector3.DOWN * 0.38
		if side > 0.0:
			verge.rect(edge_a, edge_a + out_a, edge_b + out_b, edge_b, from, 0.0)
		else:
			verge.rect(edge_a + out_a, edge_a, edge_b, edge_b + out_b, from, 0.0)


## The airport loop is a street without a grid tile: give it a pavement.
static func _loop_pavement(
	sink: BuildSink, edge: RoadEdge, a: Vector3, b: Vector3, right: Vector3
) -> void:
	var out := right.normalized()
	for side: float in [1.0, -1.0]:
		var frame := ShapeKit.frame((a + b) * 0.5 + right * side, -out * side)
		var length := a.distance_to(b)
		var walk := sink.surface(Color("#CFCBC2"), Mat.G_SLABS)
		ShapeKit.floor_rect(walk, frame, -length * 0.5, length * 0.5, -edge.sidewalk, 0.0, 0.13)
		var stone := sink.surface(PavingBuilder.KERB_TINT, Mat.G_SLABS, Mat.S_KERB)
		ShapeKit.panel(stone, frame, -length * 0.5, length * 0.5, -0.05, 0.13, 0.0)


## Right-hand unit vector at a polyline point, averaged over the bend.
static func _lateral(points: PackedVector3Array, i: int) -> Vector3:
	var along := Vector3.ZERO
	if i > 0:
		along += points[i - 1].direction_to(points[i])
	if i < points.size() - 1:
		along += points[i].direction_to(points[i + 1])
	along.y = 0.0
	return along.normalized().cross(Vector3.UP)


static func _strip_collision(
	sink: BuildSink, a: Vector3, b: Vector3, right_a: Vector3, right_b: Vector3
) -> void:
	var drop := Vector3.DOWN * 0.42
	var wide_a := right_a.normalized() * VERGE
	var wide_b := right_b.normalized() * VERGE
	var row_a := [
		a - right_a - wide_a + drop, a - right_a, a + right_a, a + right_a + wide_a + drop
	]
	var row_b := [
		b - right_b - wide_b + drop, b - right_b, b + right_b, b + right_b + wide_b + drop
	]
	for k in 3:
		sink.faces.append_array(
			[row_a[k], row_b[k + 1], row_a[k + 1], row_a[k], row_b[k], row_b[k + 1]]
		)
