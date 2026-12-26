class_name GpsRoute
extends RefCounted
## Road route between two world points for the maps. Pure logic: give it the
## graph and positions, read `line` and `remaining`. The road part starts at
## the traveller, not at the nearest junction, and is trimmed while driving.

const OFF_ROUTE: float = 55.0
## Farther than this from any road, the last leg is a straight line.
const SEARCH_RINGS: int = 5

var line: PackedVector2Array = PackedVector2Array()
var remaining: float = 0.0


func is_empty() -> bool:
	return line.size() < 2


func clear() -> void:
	line = PackedVector2Array()
	remaining = 0.0


func compute(graph: RoadGraph, from: Vector3, to: Vector3) -> void:
	line = _road_line(graph, from, to)
	remaining = length_of(line)


## Drops what was already travelled. Returns false when the traveller left the
## route and compute() should run again.
func advance(position: Vector3) -> bool:
	if is_empty():
		return true
	var here := Vector2(position.x, position.z)
	var best := INF
	var best_index := 0
	var best_point := line[0]
	# Only look ahead a little: a route may pass close to itself.
	for i in mini(line.size() - 1, 40):
		var near := Geometry2D.get_closest_point_to_segment(here, line[i], line[i + 1])
		var gap := near.distance_squared_to(here)
		if gap < best:
			best = gap
			best_index = i
			best_point = near
	if best > OFF_ROUTE * OFF_ROUTE:
		return false
	if best_index > 0 or best_point.distance_squared_to(line[0]) > 1.0:
		var rest := PackedVector2Array([best_point])
		rest.append_array(line.slice(best_index + 1))
		line = rest
		remaining = length_of(line)
	return true


static func length_of(points: PackedVector2Array) -> float:
	var total := 0.0
	for i in range(1, points.size()):
		total += points[i - 1].distance_to(points[i])
	return total


static func _road_line(graph: RoadGraph, from: Vector3, to: Vector3) -> PackedVector2Array:
	var start := graph.nearest_edge(from, SEARCH_RINGS)
	var goal := graph.nearest_edge(to, SEARCH_RINGS)
	var direct := PackedVector2Array([Vector2(from.x, from.z), Vector2(to.x, to.z)])
	if start == null or goal == null:
		return direct
	var at_start := start.closest_distance(from)
	var at_goal := goal.closest_distance(to)
	var result := PackedVector2Array()
	if start == goal:
		result = _slice(start, at_start, at_goal)
	else:
		result = _best_path(graph, start, at_start, goal, at_goal)
	if result.is_empty():
		return direct
	var end := Vector2(to.x, to.z)
	if result[-1].distance_to(end) > 6.0:
		result.append(end)
	return result


## Tries both ends of both edges and keeps the shortest whole trip.
static func _best_path(
	graph: RoadGraph, start: RoadEdge, at_start: float, goal: RoadEdge, at_goal: float
) -> PackedVector2Array:
	var best := PackedVector2Array()
	var best_length := INF
	for first: int in [start.a, start.b]:
		for last: int in [goal.a, goal.b]:
			var path := graph.find_path(graph.nodes[first], graph.nodes[last])
			if path.is_empty():
				continue
			var trip := _slice(start, at_start, 0.0 if first == start.a else start.length)
			for i in path.size() - 1:
				var edge := graph.edge_between(path[i], path[i + 1])
				_extend(trip, _flat(edge, edge.a == path[i]))
			_extend(trip, _slice(goal, 0.0 if last == goal.a else goal.length, at_goal))
			var length := length_of(trip)
			if length < best_length:
				best_length = length
				best = trip
	return best


static func _extend(trip: PackedVector2Array, more: PackedVector2Array) -> void:
	for point in more:
		if trip.is_empty() or trip[-1].distance_squared_to(point) > 0.25:
			trip.append(point)


static func _flat(edge: RoadEdge, forward: bool) -> PackedVector2Array:
	var result := PackedVector2Array()
	for point in edge.points:
		result.append(Vector2(point.x, point.z))
	if not forward:
		result.reverse()
	return result


## Part of an edge between two distances, in travel order.
static func _slice(edge: RoadEdge, from: float, to: float) -> PackedVector2Array:
	var result := PackedVector2Array()
	var steps := maxi(ceili(absf(to - from) / 16.0), 1)
	if edge.points.size() == 2:
		steps = 1
	for i in steps + 1:
		var point := edge.sample(lerpf(from, to, float(i) / steps))
		result.append(Vector2(point.x, point.z))
	return result
