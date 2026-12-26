class_name RoadGraph
extends RefCounted
## Road network of the whole island: nodes (junctions) joined by RoadEdges.
## City and town streets follow the 128 m tile borders; highways are smooth
## polylines graded over the terrain. Read-only after build().

const TILE: float = 128.0
const CARVE_CELL: float = 64.0
const STEP: float = 16.0
const TYPES: Dictionary = {
	&"avenue": {"width": 20.0, "sidewalk": 5.0, "lanes": 2, "lane_width": 3.6, "speed": 16.7},
	&"street": {"width": 13.0, "sidewalk": 4.0, "lanes": 1, "lane_width": 3.4, "speed": 12.5},
	&"highway": {"width": 19.0, "sidewalk": 0.0, "lanes": 2, "lane_width": 3.8, "speed": 27.8},
	&"road": {"width": 9.0, "sidewalk": 0.0, "lanes": 1, "lane_width": 3.6, "speed": 19.4},
	&"dirt": {"width": 6.0, "sidewalk": 0.0, "lanes": 1, "lane_width": 2.8, "speed": 9.7},
}
const TOWN_RECTS: Array[Rect2] = [
	Rect2(-3456, 512, 384, 384), Rect2(-2816, -2304, 512, 384), Rect2(256, -2944, 384, 384)
]
## Blocks merged into one lot: streets strictly inside are omitted.
const SUPERBLOCKS: Array[Dictionary] = [
	{"id": &"hill", "rect": Rect2(-1152, -512, 768, 768)},
	{"id": &"park", "rect": Rect2(-128, 0, 512, 512)},
	{"id": &"stadium", "rect": Rect2(640, -256, 256, 256)},
	{"id": &"mall", "rect": Rect2(-1024, 896, 256, 256)},
	{"id": &"steelworks", "rect": Rect2(1536, 768, 512, 384)},
	{"id": &"container_yard", "rect": Rect2(1280, 1664, 768, 384)},
	{"id": &"golf", "rect": Rect2(-2048, 1280, 384, 256)},
	{"id": &"hospital", "rect": Rect2(512, 256, 256, 128)},
	{"id": &"campus", "rect": Rect2(-1792, -384, 256, 256)},
]
## Chance that a street run is left out, by district style.
const MERGE_CHANCE: Dictionary = {
	&"residential": 0.4,
	&"luxury": 0.55,
	&"industrial": 0.6,
	&"port": 0.4,
	&"workers": 0.25,
	&"midtown": 0.15,
	&"beachfront": 0.2,
}
## Polylines (x, z). Ends must touch a grid node or another line's end.
const HIGHWAYS: Array[Dictionary] = [
	{
		"name": "Rodovia Costeira RC-1",
		"type": &"highway",
		"points": [[-2304, 640], [-2520, 655], [-2800, 690], [-3072, 640]],
	},
	{
		"name": "Rodovia do Campo RC-2",
		"type": &"highway",
		"points":
		[[-2304, 0], [-2480, -90], [-2740, -480], [-2830, -1000], [-2660, -1500], [-2560, -1920]],
	},
	{
		"name": "Rodovia da Serra RS-3",
		"type": &"highway",
		"points":
		[
			[0, -640],
			[30, -820],
			[150, -1080],
			[-60, -1400],
			[-240, -1720],
			[0, -2020],
			[290, -2230],
			[384, -2560]
		],
	},
	{
		"name": "Via Leste RL-4",
		"type": &"highway",
		"points":
		[[2304, -512], [2450, -640], [2480, -960], [2330, -1260], [1850, -1420], [1560, -1700]],
	},
	{
		"name": "Estrada da Mata",
		"type": &"road",
		"points": [[1560, -1700], [1500, -2050], [1330, -2380], [980, -2600], [640, -2688]],
	},
	{
		"name": "Estrada da Represa",
		"type": &"road",
		"points":
		[
			[1560, -1700],
			[1760, -1600],
			[2150, -1490],
			[2540, -1620],
			[2640, -1900],
			[2520, -2230],
			[2150, -2320],
			[1800, -2210],
			[1500, -2050]
		],
	},
	{
		"name": "Estrada dos Tropeiros",
		"type": &"road",
		"points":
		[
			[-2304, -2176],
			[-2000, -2240],
			[-1500, -2330],
			[-900, -2520],
			[-300, -2760],
			[256, -2816]
		],
	},
	{
		"name": "Estrada do Litoral Oeste",
		"type": &"road",
		"points":
		[[-3328, 512], [-3340, 250], [-3240, -300], [-3260, -900], [-3180, -1500], [-2816, -2048]],
	},
	{
		"name": "Acesso ao Aeroporto",
		"type": &"highway",
		"points": [[2304, 256], [2420, 256], [2560, 256]],
	},
	{
		"name": "Ladeira do Farol",
		"type": &"dirt",
		"points":
		[
			[-768, 256],
			[-770, 195],
			[-860, 150],
			[-960, 90],
			[-990, -20],
			[-960, -150],
			[-880, -240],
			[-760, -270],
			[-640, -230],
			[-600, -130],
			[-640, -30],
			[-710, 0],
			[-760, -50],
			[-768, -100]
		],
	},
	{
		"name": "Trilha do Observatório",
		"type": &"dirt",
		"points": [[-240, -1720], [-420, -1840], [-620, -1900], [-760, -2060], [-820, -2200]],
	},
	{
		"name": "Trilha da Pedreira",
		"type": &"dirt",
		"points": [[-2830, -1000], [-2500, -1060], [-2200, -1180], [-1900, -1150]],
	},
	{
		"name": "Trilha do Cabo",
		"type": &"dirt",
		"points": [[2520, -2230], [2800, -2420], [3050, -2500], [3230, -2620]],
	},
]
const AVENUE_NAMES: PackedStringArray = [
	"Av. das Marés",
	"Av. Atlântida",
	"Av. dos Estaleiros",
	"Av. Barão do Sal",
	"Av. Sete Faróis",
	"Av. do Comércio",
	"Av. Rainha do Mar",
	"Av. Independência",
	"Av. dos Ipês",
	"Av. Beira-Mar",
]
const STREET_NAMES: PackedStringArray = [
	"Rua das Conchas",
	"Rua do Cais",
	"Rua Jacarandá",
	"Rua dos Ourives",
	"Rua Mestre Valença",
	"Rua da Alfândega",
	"Rua das Acácias",
	"Rua do Trapiche",
	"Rua Capitão Romeu",
	"Rua dos Pescadores",
	"Rua Bem-te-vi",
	"Rua da Fundição",
	"Rua Dona Celeste",
	"Rua dos Cordoeiros",
	"Rua Aroeira",
	"Rua do Sereno",
]

var nodes: PackedVector3Array = PackedVector3Array()
var edges: Array[RoadEdge] = []
## Node index -> edge ids.
var adjacency: Array[PackedInt32Array] = []

var _node_lookup: Dictionary = {}
var _tile_edges: Dictionary = {}
## Cell -> Array of [from: Vector3, to: Vector3, half_width: float]
var _carve_cells: Dictionary = {}
var _astar: AStar3D = AStar3D.new()


func build() -> void:
	_build_grid(MapLayout.CITY_RECT, true)
	for rect in TOWN_RECTS:
		_build_grid(rect, false)
	_build_airport_loop()
	for highway in HIGHWAYS:
		_build_highway(highway)
	for i in nodes.size():
		_astar.add_point(i, nodes[i])
	for edge in edges:
		if not _astar.are_points_connected(edge.a, edge.b):
			_astar.connect_points(edge.a, edge.b)


# --- queries -----------------------------------------------------------------


## Edge ids whose corridor touches a tile.
func edges_in_tile(tile: Vector2i) -> PackedInt32Array:
	return _tile_edges.get(tile, PackedInt32Array())


func edges_of_node(node: int) -> PackedInt32Array:
	return adjacency[node]


## Road along one border of a tile, or null. side: Vector2i.UP is north.
func edge_on_side(tile: Vector2i, side: Vector2i) -> RoadEdge:
	var center := MapLayout.tile_rect(tile).get_center()
	var border := center + Vector2(side) * TILE * 0.5
	for id in edges_in_tile(tile):
		var middle := edges[id].sample(edges[id].length * 0.5)
		if Vector2(middle.x, middle.z).distance_to(border) < 1.0:
			return edges[id]
	return null


func edge_between(a: int, b: int) -> RoadEdge:
	for id in adjacency[a]:
		if edges[id].other(a) == b:
			return edges[id]
	return null


func nearest_node(position: Vector3) -> int:
	return _astar.get_closest_point(position)


## Closest edge to a position, searching outward tile by tile.
func nearest_edge(position: Vector3, max_ring: int = 6) -> RoadEdge:
	var center := MapLayout.tile_of(position.x, position.z)
	var best: RoadEdge = null
	var best_gap := INF
	for ring in range(0, max_ring + 1):
		for tile in _ring(center, ring):
			for id in edges_in_tile(tile):
				var edge := edges[id]
				var gap := edge.sample(edge.closest_distance(position)) - position
				var flat := gap.x * gap.x + gap.z * gap.z
				if flat < best_gap:
					best_gap = flat
					best = edge
		if best != null and best_gap < pow(float(ring) * TILE, 2.0) + 1.0:
			break
	return best


## Node indices of the shortest route.
func find_path(from: Vector3, to: Vector3) -> PackedInt64Array:
	return _astar.get_id_path(nearest_node(from), nearest_node(to))


## Route as points along road centre lines (GPS line on the maps).
func find_route_points(from: Vector3, to: Vector3) -> PackedVector3Array:
	var result := PackedVector3Array()
	var path := find_path(from, to)
	for i in path.size() - 1:
		var edge := edge_between(path[i], path[i + 1])
		var line := edge.points.duplicate()
		if edge.a != path[i]:
			line.reverse()
		result.append_array(line)
	return result


## Traffic light for approaching `node` along `edge`: &"green", &"yellow",
## &"red", or &"none" when the junction has no lights. Deterministic in time.
func signal_state(node: int, edge: RoadEdge, seconds: float) -> StringName:
	if not has_signals(node):
		return &"none"
	var away := edge.direction(0.0 if edge.a == node else edge.length)
	var north_south := absf(away.z) > absf(away.x)
	var phase := fposmod(seconds + float(node % 5) * 7.0, 32.0)
	if not north_south:
		phase = fposmod(phase + 16.0, 32.0)
	if phase < 12.0:
		return &"green"
	return &"yellow" if phase < 14.5 else &"red"


func has_signals(node: int) -> bool:
	if adjacency[node].size() < 4:
		return false
	for id in adjacency[node]:
		if edges[id].type == &"avenue":
			return true
	return false


## Half width of the widest road meeting at a node (junction size).
func junction_radius(node: int) -> float:
	var radius := 0.0
	for id in adjacency[node]:
		radius = maxf(radius, edges[id].width * 0.5)
	return radius


## Blends terrain height into graded roads around (x, z).
func carve(x: float, z: float, ground: float) -> float:
	var cell := Vector2i(floori(x / CARVE_CELL), floori(z / CARVE_CELL))
	if not _carve_cells.has(cell):
		return ground
	var point := Vector2(x, z)
	var best := INF
	var road_height := 0.0
	var half := 0.0
	for segment: Array in _carve_cells[cell]:
		var from: Vector3 = segment[0]
		var to: Vector3 = segment[1]
		var a := Vector2(from.x, from.z)
		var b := Vector2(to.x, to.z)
		var near := Geometry2D.get_closest_point_to_segment(point, a, b)
		var gap := near.distance_to(point) - float(segment[2])
		if gap < best:
			best = gap
			half = segment[2]
			road_height = lerpf(from.y, to.y, near.distance_to(a) / maxf(a.distance_to(b), 0.01))
	var shoulder := 2.0
	var margin := 10.0 + half * 2.0
	if best >= shoulder + margin:
		return ground
	# Sit slightly below the asphalt so the terrain never pokes through it.
	return lerpf(road_height - 0.12, ground, smoothstep(shoulder, shoulder + margin, best))


## True when a point is on asphalt or within `margin` of it.
func is_on_road(x: float, z: float, margin: float = 0.0) -> bool:
	var position := Vector3(x, 0.0, z)
	for id in edges_in_tile(MapLayout.tile_of(x, z)):
		var edge := edges[id]
		var gap := edge.sample(edge.closest_distance(position)) - position
		if Vector2(gap.x, gap.z).length() < edge.width * 0.5 + margin:
			return true
	return false


## Superblock id covering a point, or &"".
static func superblock_at(x: float, z: float) -> StringName:
	for block in SUPERBLOCKS:
		if (block["rect"] as Rect2).has_point(Vector2(x, z)):
			return block["id"]
	return &""


# --- construction ------------------------------------------------------------


func _build_grid(rect: Rect2, is_city: bool) -> void:
	var columns := roundi(rect.size.x / TILE)
	var rows := roundi(rect.size.y / TILE)
	for row in rows + 1:
		for column in columns + 1:
			var x := rect.position.x + column * TILE
			var z := rect.position.y + row * TILE
			if column < columns:
				_grid_edge(Vector2(x, z), Vector2(x + TILE, z), row, is_city)
			if row < rows:
				_grid_edge(Vector2(x, z), Vector2(x, z + TILE), column, is_city)


func _grid_edge(from: Vector2, to: Vector2, line: int, is_city: bool) -> void:
	var middle := (from + to) * 0.5
	for block in SUPERBLOCKS:
		var inner: Rect2 = (block["rect"] as Rect2).grow(-1.0)
		if is_city and inner.has_point(middle):
			return
	var avenue := is_city and line % 4 == 0
	if is_city and not avenue and _is_merged(from, to, line):
		return
	var names := AVENUE_NAMES if avenue else STREET_NAMES
	var horizontal := is_equal_approx(from.y, to.y)
	var label: int = line / 4 if avenue else line
	var road_name := names[(label * 2 + (0 if horizontal else 1)) % names.size()]
	var ends := PackedVector3Array([_on_ground(from), _on_ground(to)])
	_add_edge(ends, &"avenue" if avenue else &"street", road_name)


## Bigger blocks in calmer districts: whole street runs between two avenues
## are left out (seeded), unless a named place needs that kerb.
func _is_merged(from: Vector2, to: Vector2, line: int) -> bool:
	var middle := (from + to) * 0.5
	var chance: float = MERGE_CHANCE.get(MapLayout.region_at(middle.x, middle.y)["style"], 0.0)
	if chance <= 0.0:
		return false
	var horizontal := is_equal_approx(from.y, to.y)
	var origin := MapLayout.CITY_RECT.position
	var along := (middle.x - origin.x) if horizontal else (middle.y - origin.y)
	var run := floori(along / (TILE * 4.0))
	if float(hash(Vector3i(line, run, 1 if horizontal else 2)) % 1000) / 1000.0 >= chance:
		return false
	var start := run * TILE * 4.0
	var low := (
		Vector2(origin.x + start, from.y) if horizontal else Vector2(from.x, origin.y + start)
	)
	var size := Vector2(TILE * 4.0, 0.0) if horizontal else Vector2(0.0, TILE * 4.0)
	var corridor := Rect2(low, size).grow(TILE)
	for block in SUPERBLOCKS:
		if (block["rect"] as Rect2).grow(1.0).intersects(corridor.grow(2.0 - TILE)):
			return false
	for lot in PoiCatalog.LOTS:
		if corridor.has_point(Vector2(lot["at"][0], lot["at"][1])):
			return false
	return MapLayout.region_at(middle.x, middle.y)["style"] == _run_style(low, size)


## Style at the middle of a run, so runs across a district border stay whole.
func _run_style(low: Vector2, size: Vector2) -> StringName:
	var middle := low + size * 0.5
	return MapLayout.region_at(middle.x + 1.0, middle.y + 1.0)["style"]


func _build_airport_loop() -> void:
	var corners: Array[Vector2] = [
		Vector2(2560, 256),
		Vector2(2560, 0),
		Vector2(2720, 0),
		Vector2(2720, 512),
		Vector2(2560, 512)
	]
	for i in corners.size():
		var from := _on_ground(corners[i])
		var to := _on_ground(corners[(i + 1) % corners.size()])
		_add_edge(PackedVector3Array([from, to]), &"street", "Alameda Albatroz")


func _on_ground(point: Vector2) -> Vector3:
	return Vector3(point.x, MapLayout.ground_without_roads(point.x, point.y), point.y)


func _build_highway(data: Dictionary) -> void:
	var control := PackedVector2Array()
	for pair: Array in data["points"]:
		control.append(Vector2(pair[0], pair[1]))
	var flat := _catmull_rom(control)
	var graded := _grade(flat, data["type"])
	# Split where other lines already have, or later attach, a node.
	var start := 0
	for i in range(1, graded.size()):
		var is_last := i == graded.size() - 1
		if is_last or (i > 2 and _is_shared_control(flat[i], data)):
			_add_edge(graded.slice(start, i + 1), data["type"], data["name"])
			start = i
	for i in graded.size() - 1:
		_register_carve(graded[i], graded[i + 1], TYPES[data["type"]]["width"] * 0.5)


## Does another highway start or end exactly here?
func _is_shared_control(point: Vector2, own: Dictionary) -> bool:
	for highway in HIGHWAYS:
		if highway["name"] == own["name"]:
			continue
		var points: Array = highway["points"]
		for pair: Array in [points[0], points[-1]]:
			if point.distance_to(Vector2(pair[0], pair[1])) < 0.5:
				return true
	return false


func _catmull_rom(control: PackedVector2Array) -> PackedVector2Array:
	var result := PackedVector2Array()
	for i in control.size() - 1:
		var before := control[maxi(i - 1, 0)]
		var after := control[mini(i + 2, control.size() - 1)]
		var steps := maxi(ceili(control[i].distance_to(control[i + 1]) / STEP), 1)
		for s in steps:
			result.append(
				control[i].cubic_interpolate(control[i + 1], before, after, float(s) / float(steps))
			)
	result.append(control[-1])
	return result


func _grade(flat: PackedVector2Array, type: StringName) -> PackedVector3Array:
	var heights := PackedFloat32Array()
	for point in flat:
		heights.append(maxf(MapLayout.ground_without_roads(point.x, point.y), 3.5))
	# A junction already placed by an earlier road pins its height.
	var pinned: Dictionary = {}
	for i in flat.size():
		var key := _node_key(flat[i])
		if _node_lookup.has(key):
			heights[i] = nodes[_node_lookup[key]].y
			pinned[i] = true
	var passes := 14 if type == &"dirt" else 60
	for _pass in passes:
		var next := heights.duplicate()
		for i in range(1, heights.size() - 1):
			if not pinned.has(i):
				next[i] = (heights[i - 1] + heights[i] * 2.0 + heights[i + 1]) * 0.25
		heights = next
	_limit_grade(flat, heights, pinned, 0.2 if type == &"dirt" else 0.095)
	var result := PackedVector3Array()
	for i in flat.size():
		result.append(Vector3(flat[i].x, heights[i], flat[i].y))
	return result


## Clamps slope step by step from both ends until the whole line is drivable.
func _limit_grade(
	flat: PackedVector2Array, heights: PackedFloat32Array, pinned: Dictionary, limit: float
) -> void:
	for _pass in 40:
		for i in range(1, heights.size()):
			if not pinned.has(i):
				var rise := flat[i].distance_to(flat[i - 1]) * limit
				heights[i] = clampf(heights[i], heights[i - 1] - rise, heights[i - 1] + rise)
		for i in range(heights.size() - 2, -1, -1):
			if not pinned.has(i):
				var rise := flat[i].distance_to(flat[i + 1]) * limit
				heights[i] = clampf(heights[i], heights[i + 1] - rise, heights[i + 1] + rise)


func _register_carve(from: Vector3, to: Vector3, half: float) -> void:
	var reach := half + 2.0 + 10.0 + half * 2.0
	var low := Vector2(minf(from.x, to.x), minf(from.z, to.z)) - Vector2(reach, reach)
	var high := Vector2(maxf(from.x, to.x), maxf(from.z, to.z)) + Vector2(reach, reach)
	for cx in range(floori(low.x / CARVE_CELL), floori(high.x / CARVE_CELL) + 1):
		for cz in range(floori(low.y / CARVE_CELL), floori(high.y / CARVE_CELL) + 1):
			var cell := Vector2i(cx, cz)
			if not _carve_cells.has(cell):
				_carve_cells[cell] = []
			(_carve_cells[cell] as Array).append([from, to, half])


func _add_edge(line: PackedVector3Array, type: StringName, road_name: String) -> void:
	var spec: Dictionary = TYPES[type]
	var edge := RoadEdge.new()
	edge.id = edges.size()
	edge.a = _node_for(line[0])
	edge.b = _node_for(line[-1])
	edge.type = type
	edge.name = road_name
	edge.width = spec["width"]
	edge.sidewalk = spec["sidewalk"]
	edge.lanes_per_direction = spec["lanes"]
	edge.lane_width = spec["lane_width"]
	edge.speed_limit = spec["speed"]
	edge.points = line
	edge.finalize()
	edges.append(edge)
	adjacency[edge.a].append(edge.id)
	adjacency[edge.b].append(edge.id)
	var reach := edge.width * 0.5 + edge.sidewalk + 1.0
	for i in line.size() - 1:
		var low := MapLayout.tile_of(
			minf(line[i].x, line[i + 1].x) - reach, minf(line[i].z, line[i + 1].z) - reach
		)
		var high := MapLayout.tile_of(
			maxf(line[i].x, line[i + 1].x) + reach, maxf(line[i].z, line[i + 1].z) + reach
		)
		for tx in range(low.x, high.x + 1):
			for tz in range(low.y, high.y + 1):
				_index_tile(Vector2i(tx, tz), edge.id)


func _index_tile(tile: Vector2i, edge_id: int) -> void:
	var list: PackedInt32Array = _tile_edges.get(tile, PackedInt32Array())
	if not list.has(edge_id):
		list.append(edge_id)
		_tile_edges[tile] = list


func _node_for(position: Vector3) -> int:
	var key := _node_key(Vector2(position.x, position.z))
	if _node_lookup.has(key):
		return _node_lookup[key]
	_node_lookup[key] = nodes.size()
	nodes.append(position)
	adjacency.append(PackedInt32Array())
	return nodes.size() - 1


func _node_key(point: Vector2) -> Vector2i:
	return Vector2i(roundi(point.x), roundi(point.y))


func _ring(center: Vector2i, ring: int) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	for dx in range(-ring, ring + 1):
		for dz in range(-ring, ring + 1):
			if maxi(absi(dx), absi(dz)) == ring:
				result.append(center + Vector2i(dx, dz))
	return result
