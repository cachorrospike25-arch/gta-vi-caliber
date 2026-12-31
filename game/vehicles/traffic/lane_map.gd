class_name LaneMap
extends RefCounted
## All lanes of the island as curves: the lanes of every road and the turns
## that join them at junctions. Built on demand from RoadGraph and kept.
## Every traffic simulation owns one, because lanes know who is on them.

## Turns begin this far before a crossing: the radius of the kerb.
const CORNER: float = 4.0
## Front bumpers wait here, measured from the crossing: the painted line is
## at 9.0 m (see ground.gdshader), zebra stripes in front of it.
const STOP_LINE: float = 9.5
## Two turns closer than this cannot be used at the same time.
const CLEAR: float = 2.75
const AHEAD_ANGLE: float = deg_to_rad(38.0)
const SIDE_GRIP: float = 2.5
## Braking (m/s^2) assumed before bends.
const EASE: float = 1.7
const MEDIAN: float = 0.6

static var _shared: LaneMap = null
## Edge -> 1 when it leads on at both ends, 0 on the way to a dead end.
static var _open: PackedByteArray = PackedByteArray()

var graph: RoadGraph

var _roads: Dictionary = {}
var _turns: Dictionary = {}
var _inbound: Dictionary = {}
var _clashes: Dictionary = {}


func _init() -> void:
	graph = MapLayout.roads()
	RoadIndex.ensure_built()


## Geometry for drivers that take no part in the ambient traffic.
static func shared() -> LaneMap:
	if _shared == null:
		_shared = LaneMap.new()
	return _shared


# --- lanes --------------------------------------------------------------------------


func road(edge: RoadEdge, forward: bool, index: int) -> TrafficLane:
	var key := edge.id * 16 + (8 if forward else 0) + index
	if not _roads.has(key):
		_build_road(edge, forward)
	return _roads[key]


## Lanes that end at a junction.
func inbound(node: int) -> Array:
	if not _inbound.has(node):
		var list: Array = []
		for id in graph.adjacency[node]:
			var edge := graph.edges[id]
			for i in edge.lanes_per_direction:
				list.append(road(edge, edge.b == node, i))
		_inbound[node] = list
	return _inbound[node]


## Lane closest to a position. `toward` (optional) prefers lanes that lead
## that way; `through` leaves out roads that end nowhere.
func nearest(at: Vector3, toward: Vector3 = Vector3.ZERO, through: bool = false) -> TrafficLane:
	var edge := graph.nearest_edge(at)
	if edge == null or through and not is_open(edge.id):
		return null
	var best: TrafficLane = null
	var best_score := INF
	for forward: bool in [true, false]:
		for i in edge.lanes_per_direction:
			var lane := road(edge, forward, i)
			var spot := lane.locate(at)
			var score := absf(spot.y)
			if toward != Vector3.ZERO:
				score += 4.0 - 4.0 * lane.heading(spot.x).dot(toward)
			if score < best_score:
				best_score = score
				best = lane
	return best


## Middle of a lane, metres right of the centre line of the road.
static func lane_side(edge: RoadEdge, index: int) -> float:
	var median := MEDIAN if edge.type in [&"avenue", &"highway"] else 0.0
	return median + edge.lane_width * (float(index) + 0.5)


func _build_road(edge: RoadEdge, forward: bool) -> void:
	var line := _smooth(RoadIndex.line(edge)) if edge.points.size() > 2 else edge.points
	var total := 0.0
	for i in line.size() - 1:
		total += line[i].distance_to(line[i + 1])
	line = _cut(line, setback(edge, edge.a), total - setback(edge, edge.b))
	if not forward:
		line.reverse()
	var lift := Vector3.UP * (0.02 if edge.points.size() > 2 else 0.0)
	var across := PackedVector3Array()
	for i in line.size():
		line[i] += lift
	for i in line.size():
		var along := Vector3.ZERO
		if i > 0:
			along += line[i - 1].direction_to(line[i])
		if i < line.size() - 1:
			along += line[i].direction_to(line[i + 1])
		along.y = 0.0
		across.append(along.normalized().cross(Vector3.UP))
	var target := edge.b if forward else edge.a
	for index in edge.lanes_per_direction:
		var lane := TrafficLane.new()
		lane.edge = edge
		lane.forward = forward
		lane.index = index
		lane.node = target
		lane.side = lane_side(edge, index)
		lane.limit = edge.speed_limit
		lane.lay(line, across)
		lane.speeds = _bend_speeds(lane, edge.speed_limit)
		if graph.adjacency[target].size() > 2:
			var line_gap := STOP_LINE - CORNER if RoadIndex.has_crosswalk(target) else 0.8
			lane.stop_at = lane.length - line_gap
		_roads[edge.id * 16 + (8 if forward else 0) + index] = lane


## Metres an edge leaves free around one of its nodes for the turns.
func setback(edge: RoadEdge, node: int) -> float:
	if graph.adjacency[node].size() < 2:
		return 6.0
	var trim := RoadIndex.trim(edge, node)
	if trim <= 0.0:
		trim = graph.junction_radius(node)
	return trim + CORNER


## Winding roads are 16 m chords; vehicles want something rounder. Heights
## stay on the chords, where the asphalt is.
static func _smooth(line: PackedVector3Array) -> PackedVector3Array:
	var result := PackedVector3Array()
	for i in line.size() - 1:
		var a := line[i]
		var b := line[i + 1]
		var before := line[maxi(i - 1, 0)]
		var after := line[mini(i + 2, line.size() - 1)]
		var steps := clampi(roundi(a.distance_to(b) / 4.0), 1, 6)
		for k in steps:
			var t := float(k) / float(steps)
			var point := a.cubic_interpolate(b, before, after, t)
			point.y = lerpf(a.y, b.y, t)
			result.append(point)
	result.append(line[-1])
	return result


## The part of a line between two distances.
static func _cut(line: PackedVector3Array, from: float, to: float) -> PackedVector3Array:
	var result := PackedVector3Array()
	var run := 0.0
	for i in line.size() - 1:
		var size := line[i].distance_to(line[i + 1])
		var low := maxf(from - run, 0.0)
		var high := minf(to - run, size)
		if high > low and size > 0.0:
			if result.is_empty():
				result.append(line[i].lerp(line[i + 1], low / size))
			var end := line[i].lerp(line[i + 1], high / size)
			if end.distance_squared_to(result[-1]) > 0.04:
				result.append(end)
		run += size
	return result


## Speed for the bends of a lane, easing off in time before each of them.
static func _bend_speeds(lane: TrafficLane, limit: float) -> PackedFloat32Array:
	var count := lane.points.size()
	var result := PackedFloat32Array()
	result.resize(count)
	result.fill(limit)
	for i in range(1, count - 1):
		var a := lane.points[i - 1].direction_to(lane.points[i])
		var b := lane.points[i].direction_to(lane.points[i + 1])
		var bend := Vector2(a.x, a.z).angle_to(Vector2(b.x, b.z))
		var step := (lane.marks[i + 1] - lane.marks[i - 1]) * 0.5
		if absf(bend) > 0.002:
			result[i] = minf(limit, sqrt(SIDE_GRIP * step / absf(bend)))
	for i in range(count - 2, -1, -1):
		var step := lane.marks[i + 1] - lane.marks[i]
		result[i] = minf(result[i], sqrt(result[i + 1] * result[i + 1] + 2.0 * EASE * step))
	return result


# --- turns --------------------------------------------------------------------------


## Ways to go on from the end of a road lane. Keeps right: left turns start
## in the lane next to the middle, right turns in the outer one.
func turns(lane: TrafficLane) -> Array:
	var key := lane.edge.id * 16 + (8 if lane.forward else 0) + lane.index
	if _turns.has(key):
		return _turns[key]
	var list: Array = []
	var ways: Array = _arms(lane)
	var outer := lane.index == lane.edge.lanes_per_direction - 1
	for way: Array in ways:
		var angle: float = way[2]
		var last: int = (way[0] as RoadEdge).lanes_per_direction - 1
		if absf(angle) <= AHEAD_ANGLE:
			list.append(_turn(lane, way, last if outer else mini(lane.index, last)))
		elif angle > 0.0 and lane.index == 0:
			list.append(_turn(lane, way, 0))
		elif angle < 0.0 and outer:
			list.append(_turn(lane, way, last))
	if list.is_empty():
		# The road simply bends here, or this lane has no way of its own.
		for way: Array in ways:
			var last: int = (way[0] as RoadEdge).lanes_per_direction - 1
			list.append(_turn(lane, way, mini(lane.index, last)))
	_turns[key] = list
	return list


## The turn from one lane into a given road, or null when there is none.
func turn_into(lane: TrafficLane, edge: RoadEdge) -> TrafficLane:
	for turn: TrafficLane in turns(lane):
		if turn.to.edge == edge:
			return turn
	return null


## A turn between any two lanes, also those the rules of turns() leave out.
func join(lane: TrafficLane, to: TrafficLane) -> TrafficLane:
	for turn: TrafficLane in turns(lane):
		if turn.to == to:
			return turn
	var start := lane.heading(lane.length)
	return _turn(lane, [to.edge, to.forward, _angle(start, to.heading(0.0))], to.index)


## Roads that leave the junction: [edge, forward, angle], without going back.
func _arms(lane: TrafficLane) -> Array:
	var result: Array = []
	var start := lane.heading(lane.length)
	for id in graph.adjacency[lane.node]:
		var edge := graph.edges[id]
		if edge == lane.edge:
			continue
		var forward := edge.a == lane.node
		var out := road(edge, forward, 0)
		result.append([edge, forward, _angle(start, out.heading(0.0))])
	return result


## + when `b` points left of `a`.
static func _angle(a: Vector3, b: Vector3) -> float:
	return -Vector2(a.x, a.z).angle_to(Vector2(b.x, b.z))


func _turn(lane: TrafficLane, way: Array, index: int) -> TrafficLane:
	var out := road(way[0], way[1], index)
	var turn := TrafficLane.new()
	turn.node = lane.node
	turn.from = lane
	turn.to = out
	turn.angle = way[2]
	var a := lane.place(lane.length)
	var b := out.place(0.0)
	var way_a := lane.heading(lane.length)
	var way_b := out.heading(0.0)
	var chord := a.distance_to(b)
	var bend := absf(turn.angle)
	var handle := chord * lerpf(0.334, 0.391, clampf(bend / (PI * 0.5), 0.0, 1.0))
	var steps := 10 if bend > 0.3 else 5
	var line := PackedVector3Array()
	for i in steps + 1:
		line.append(
			a.bezier_interpolate(a + way_a * handle, b - way_b * handle, b, float(i) / steps)
		)
	var across := PackedVector3Array()
	for i in line.size():
		var along := way_a if i == 0 else way_b
		if i > 0 and i < line.size() - 1:
			along = line[i - 1].direction_to(line[i + 1])
		along.y = 0.0
		across.append(along.normalized().cross(Vector3.UP))
	turn.lay(line, across)
	var pace := minf(lane.limit, out.limit)
	if bend > 0.12:
		pace = minf(pace, sqrt(SIDE_GRIP * turn.length / bend))
	turn.limit = pace
	turn.speeds = PackedFloat32Array()
	turn.speeds.resize(line.size())
	turn.speeds.fill(pace)
	return turn


# --- conflicts -------------------------------------------------------------------------


## True when two turns of one junction cross, touch or end in the same lane.
## Turns that start in the same lane follow each other and never clash.
func clash(a: TrafficLane, b: TrafficLane) -> bool:
	if a.from == b.from:
		return false
	if a.to == b.to:
		return true
	return _separation(a, b, true) < CLEAR


## Metres along turn `a` after which it has left the path of its sibling `b`.
func parting(a: TrafficLane, b: TrafficLane) -> float:
	return _separation(a, b, false)


func _separation(a: TrafficLane, b: TrafficLane, crossing: bool) -> float:
	var key := [a.get_instance_id(), b.get_instance_id()]
	if _clashes.has(key):
		return _clashes[key]
	var result := INF if crossing else a.length
	for i in a.points.size() - 1:
		var p1 := Vector2(a.points[i].x, a.points[i].z)
		var p2 := Vector2(a.points[i + 1].x, a.points[i + 1].z)
		var gap := INF
		for k in b.points.size() - 1:
			var q1 := Vector2(b.points[k].x, b.points[k].z)
			var q2 := Vector2(b.points[k + 1].x, b.points[k + 1].z)
			var ends := Geometry2D.get_closest_points_between_segments(p1, p2, q1, q2)
			gap = minf(gap, ends[0].distance_to(ends[1]))
		if crossing:
			result = minf(result, gap)
		elif gap > CLEAR:
			result = a.marks[i]
			break
	_clashes[key] = result
	if crossing:
		_clashes[[key[1], key[0]]] = result
	return result


# --- dead ends ----------------------------------------------------------------------------


## False for roads that only lead to a dead end.
func is_open(edge_id: int) -> bool:
	if _open.is_empty():
		_find_dead_ends()
	return _open[edge_id] == 1


func _find_dead_ends() -> void:
	var open := PackedByteArray()
	open.resize(graph.edges.size())
	open.fill(1)
	var ways := PackedInt32Array()
	var pending: Array[int] = []
	for node in graph.nodes.size():
		ways.append(graph.adjacency[node].size())
		if ways[node] == 1:
			pending.append(node)
	while not pending.is_empty():
		var node: int = pending.pop_back()
		for id in graph.adjacency[node]:
			if open[id] == 1:
				open[id] = 0
				var other := graph.edges[id].other(node)
				ways[other] -= 1
				if ways[other] == 1:
					pending.append(other)
	_open = open
