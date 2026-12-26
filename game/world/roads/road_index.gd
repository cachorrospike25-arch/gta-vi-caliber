class_name RoadIndex
extends RefCounted
## Which tile draws which piece of road. Grid streets lie on tile borders:
## the tile south or east of a street owns its asphalt, every block owns the
## pavement around itself. Winding roads are cut into short pieces that
## belong to the tile under their middle. Built once, then read-only.

const NORTH: int = 0
const EAST: int = 1
const SOUTH: int = 2
const WEST: int = 3
const CORNER_RADIUS: float = 4.0
## How far beside a winding road the land still follows it (m).
const BED_REACH: float = 24.0
## Length over which a side road rises or falls to the road it joins (m).
const GRADE_REACH: float = 46.0

static var _sides: Dictionary = {}
static var _owned: Dictionary = {}
static var _strips: Dictionary = {}
static var _junctions: Dictionary = {}
static var _arms: Dictionary = {}
static var _beds: Dictionary = {}
static var _lines: Dictionary = {}
static var _built: bool = false


static func ensure_built() -> void:
	if _built:
		return
	var graph := MapLayout.roads()
	for edge in graph.edges:
		if is_grid(edge):
			_add_grid_edge(edge)
		else:
			var points := _graded(edge)
			_lines[edge.id] = points
			for i in points.size() - 1:
				var length := points[i].distance_to(points[i + 1])
				var parts := maxi(ceili(length / 40.0), 1)
				for k in parts:
					var middle := points[i].lerp(points[i + 1], (k + 0.5) / parts)
					var owner := MapLayout.tile_of(middle.x + 0.01, middle.z + 0.01)
					_push(_strips, owner, [edge.id, i, float(k) / parts, float(k + 1) / parts])
			_add_beds(edge)
	for node in graph.nodes.size():
		var at := graph.nodes[node]
		_push(_junctions, MapLayout.tile_of(at.x + 0.5, at.z + 0.5), node)
		_add_arms(node)
	_built = true


## Streets on the four borders of a tile (null where there is none).
static func sides(tile: Vector2i) -> Array:
	return _sides.get(tile, [null, null, null, null])


static func has_sides(tile: Vector2i) -> bool:
	return _sides.has(tile)


## Grid edges whose asphalt this tile draws.
static func owned_edges(tile: Vector2i) -> Array:
	return _owned.get(tile, [])


## Pieces of winding roads: [edge id, segment, from, to] with 0..1 fractions.
static func strips(tile: Vector2i) -> Array:
	return _strips.get(tile, [])


## Centre line of a winding road as it is built: the layout's line, levelled
## where a side road joins a wider one.
static func line(edge: RoadEdge) -> PackedVector3Array:
	return _lines.get(edge.id, edge.points)


static func junctions(tile: Vector2i) -> Array:
	return _junctions.get(tile, [])


## Streets leaving the grid corner (x, z in tiles): [y, half width north,
## pavement north, then the same for east, south and west]. Empty if none.
static func grid_arms(corner: Vector2i) -> PackedFloat32Array:
	return _arms.get(corner, PackedFloat32Array())


## Centre-line segments of winding roads that shape the land of a tile:
## [from, to, half width]. Includes those just outside it.
static func beds(tile: Vector2i) -> Array:
	return _beds.get(tile, [])


static func is_grid(edge: RoadEdge) -> bool:
	if edge.points.size() != 2 or edge.type not in [&"avenue", &"street"]:
		return false
	var a := edge.points[0]
	var b := edge.points[1]
	return (
		absf(edge.length - RoadGraph.TILE) < 0.5
		and _on_border(a.x)
		and _on_border(a.z)
		and _on_border(b.x)
		and _on_border(b.z)
	)


## Half widths of the roads meeting at a node: x = of those running
## north-south, y = of those running east-west. 0 when there is none.
static func crossing(node: int) -> Vector2:
	var graph := MapLayout.roads()
	var result := Vector2.ZERO
	for id in graph.adjacency[node]:
		var edge := graph.edges[id]
		var along := edge.direction(0.0 if edge.a == node else edge.length)
		if absf(along.z) > absf(along.x):
			result.x = maxf(result.x, edge.width * 0.5)
		else:
			result.y = maxf(result.y, edge.width * 0.5)
	return result


## Metres of asphalt an edge gives up to the junction at one of its nodes.
static func trim(edge: RoadEdge, node: int) -> float:
	var at := MapLayout.roads().nodes[node]
	if not (_on_border(at.x) and _on_border(at.z)):
		return 0.0
	var along := edge.direction(0.0 if edge.a == node else edge.length)
	var half := crossing(node)
	return half.x if absf(along.x) > absf(along.z) else half.y


## Painted crossings exist where three or more streets meet in town.
static func has_crosswalk(node: int) -> bool:
	var graph := MapLayout.roads()
	if graph.adjacency[node].size() < 3:
		return false
	for id in graph.adjacency[node]:
		if graph.edges[id].type in [&"avenue", &"street"]:
			return true
	return false


## The arm of `node` that points to a side (NORTH..WEST), or null.
static func arm(node: int, side: int) -> RoadEdge:
	var graph := MapLayout.roads()
	for id in graph.adjacency[node]:
		var edge := graph.edges[id]
		var away := edge.direction(0.0 if edge.a == node else edge.length)
		if edge.a != node:
			away = -away
		var facing := NORTH
		if absf(away.x) > absf(away.z):
			facing = EAST if away.x > 0.0 else WEST
		else:
			facing = SOUTH if away.z > 0.0 else NORTH
		if facing == side:
			return edge
	return null


static func _add_grid_edge(edge: RoadEdge) -> void:
	var middle := edge.sample(edge.length * 0.5)
	var horizontal := absf(edge.points[1].x - edge.points[0].x) > 1.0
	if horizontal:
		var south := MapLayout.tile_of(middle.x, middle.z + 1.0)
		_set_side(south, NORTH, edge)
		_set_side(south + Vector2i(0, -1), SOUTH, edge)
		_push(_owned, south, edge)
	else:
		var east := MapLayout.tile_of(middle.x + 1.0, middle.z)
		_set_side(east, WEST, edge)
		_set_side(east + Vector2i(-1, 0), EAST, edge)
		_push(_owned, east, edge)


static func _add_arms(node: int) -> void:
	var at := MapLayout.roads().nodes[node]
	if not (_on_border(at.x) and _on_border(at.z)):
		return
	var arms := PackedFloat32Array([at.y, 0, 0, 0, 0, 0, 0, 0, 0])
	var count := 0
	for side: int in [NORTH, EAST, SOUTH, WEST]:
		var edge := arm(node, side)
		if edge != null and is_grid(edge):
			arms[1 + side * 2] = edge.width * 0.5
			arms[2 + side * 2] = edge.sidewalk
			count += 1
	if count > 0:
		var corner := Vector2i(roundi(at.x / RoadGraph.TILE), roundi(at.z / RoadGraph.TILE))
		_arms[corner] = arms


static func _add_beds(edge: RoadEdge) -> void:
	var half := edge.width * 0.5
	var reach := half + BED_REACH
	var points := line(edge)
	for i in points.size() - 1:
		var from := points[i]
		var to := points[i + 1]
		var low := MapLayout.tile_of(minf(from.x, to.x) - reach, minf(from.z, to.z) - reach)
		var high := MapLayout.tile_of(maxf(from.x, to.x) + reach, maxf(from.z, to.z) + reach)
		for x in range(low.x, high.x + 1):
			for z in range(low.y, high.y + 1):
				_push(_beds, Vector2i(x, z), [from, to, half])


static func _graded(edge: RoadEdge) -> PackedVector3Array:
	var main_a := _main_road(edge.a, edge)
	var main_b := _main_road(edge.b, edge)
	if main_a.is_empty() and main_b.is_empty():
		return edge.points
	var marks: Array[float] = []
	var run := 0.0
	for i in edge.points.size():
		marks.append(run)
		if i < edge.points.size() - 1:
			run += edge.points[i].distance_to(edge.points[i + 1])
	var at := 4.0
	while at < minf(GRADE_REACH, edge.length * 0.5):
		if not main_a.is_empty():
			marks.append(at)
		if not main_b.is_empty():
			marks.append(edge.length - at)
		at += 4.0
	marks.sort()
	var result := PackedVector3Array()
	var last := -INF
	for mark in marks:
		if mark - last < 0.4:
			continue
		last = mark
		var point := edge.sample(mark)
		point.y = _joined_height(point, mark, main_a)
		point.y = _joined_height(point, edge.length - mark, main_b)
		result.append(point)
	return result


## Roads a side road joins at `node`, or empty if `edge` is the main one.
static func _main_road(node: int, edge: RoadEdge) -> Array[RoadEdge]:
	var graph := MapLayout.roads()
	var result: Array[RoadEdge] = []
	if graph.adjacency[node].size() < 3:
		return result
	for id in graph.adjacency[node]:
		if id != edge.id and graph.edges[id].name == edge.name:
			return result
	for id in graph.adjacency[node]:
		if id != edge.id:
			result.append(graph.edges[id])
	return result


static func _joined_height(point: Vector3, distance: float, main: Array[RoadEdge]) -> float:
	if main.is_empty() or distance > GRADE_REACH:
		return point.y
	var best := INF
	var level := point.y
	var half := 0.0
	for edge in main:
		var near := edge.sample(edge.closest_distance(point))
		var gap := Vector2(near.x - point.x, near.z - point.z).length()
		if gap < best:
			best = gap
			level = near.y
		half = maxf(half, edge.width * 0.5)
	return lerpf(level, point.y, smoothstep(half + 1.5, GRADE_REACH - 2.0, distance))


static func _set_side(tile: Vector2i, side: int, edge: RoadEdge) -> void:
	if not _sides.has(tile):
		_sides[tile] = [null, null, null, null]
	_sides[tile][side] = edge


static func _push(target: Dictionary, tile: Vector2i, value: Variant) -> void:
	if not target.has(tile):
		target[tile] = []
	(target[tile] as Array).append(value)


static func _on_border(value: float) -> bool:
	return absf(fposmod(value + 1.0, RoadGraph.TILE) - 1.0) < 0.1
