class_name MissionRoute
extends RefCounted
## Polylines that mission vehicles, police units and races move along.
## Pure functions over RoadGraph: safe in tests and while nothing is loaded.

const SPACING: float = 12.0


## Right-hand lane line from one point to another through the road network.
## The first and last points are the given positions.
static func by_road(from: Vector3, to: Vector3, lane: int = 0) -> PackedVector3Array:
	var graph := MapLayout.roads()
	var path := graph.find_path(from, to)
	var result := PackedVector3Array([from])
	for i in path.size() - 1:
		var edge := graph.edge_between(path[i], path[i + 1])
		if edge != null:
			_append_lane(result, edge, edge.a == path[i], lane)
	_trim_ends(result, from, to)
	result.append(to)
	return result


## Joins several stops into one line.
static func through(stops: Array[Vector3], lane: int = 0) -> PackedVector3Array:
	var result := PackedVector3Array()
	for i in stops.size() - 1:
		var leg := by_road(stops[i], stops[i + 1], lane)
		result.append_array(leg if result.is_empty() else leg.slice(1))
	return result


## Straight legs cut into short pieces (boats, people, off-road).
static func straight(stops: Array[Vector3], spacing: float = SPACING) -> PackedVector3Array:
	var result := PackedVector3Array()
	for i in stops.size() - 1:
		var steps := maxi(ceili(stops[i].distance_to(stops[i + 1]) / spacing), 1)
		for step in steps:
			result.append(stops[i].lerp(stops[i + 1], float(step) / steps))
	if not stops.is_empty():
		result.append(stops[-1])
	return result


static func length(points: PackedVector3Array) -> float:
	var total := 0.0
	for i in range(1, points.size()):
		total += points[i - 1].distance_to(points[i])
	return total


## Moves `distance` metres along the line from a cursor (segment + fraction
## as a float). Returns [position, new_cursor, direction].
static func advance(points: PackedVector3Array, cursor: float, distance: float) -> Array:
	if points.size() < 2:
		return [points[0] if points.size() == 1 else Vector3.ZERO, cursor, Vector3.FORWARD]
	var index := clampi(int(cursor), 0, points.size() - 2)
	var fraction := clampf(cursor - index, 0.0, 1.0)
	var left := distance
	while true:
		var span := maxf(points[index].distance_to(points[index + 1]), 0.001)
		var room := span * (1.0 - fraction)
		if left < room or index >= points.size() - 2:
			fraction = minf(fraction + left / span, 1.0)
			break
		left -= room
		index += 1
		fraction = 0.0
	var heading := points[index].direction_to(points[index + 1])
	return [points[index].lerp(points[index + 1], fraction), index + fraction, heading]


## Cursor of the point on the line closest to a position (XZ).
static func closest_cursor(points: PackedVector3Array, position: Vector3) -> float:
	var best := INF
	var result := 0.0
	var flat := Vector2(position.x, position.z)
	for i in points.size() - 1:
		var a := Vector2(points[i].x, points[i].z)
		var b := Vector2(points[i + 1].x, points[i + 1].z)
		var near := Geometry2D.get_closest_point_to_segment(flat, a, b)
		var gap := near.distance_squared_to(flat)
		if gap < best:
			best = gap
			result = i + clampf(a.distance_to(near) / maxf(a.distance_to(b), 0.001), 0.0, 1.0)
	return result


## Seconds a vehicle needs, slowed a little by junctions.
static func travel_time(points: PackedVector3Array, speed: float) -> float:
	return length(points) / maxf(speed, 0.1) * 1.15


static func _append_lane(
	line: PackedVector3Array, edge: RoadEdge, forward: bool, lane: int
) -> void:
	var inset := minf(edge.width * 0.5 + 2.0, edge.length * 0.25)
	var used_lane := mini(lane, edge.lanes_per_direction - 1)
	var span := edge.length - inset * 2.0
	var steps := maxi(ceili(span / SPACING), 1)
	for step in steps + 1:
		var along := inset + span * float(step) / steps
		if not forward:
			along = edge.length - along
		line.append(edge.lane_point(forward, used_lane, along))


## Drops lane points that would send the vehicle back to the first junction
## or past the destination.
static func _trim_ends(line: PackedVector3Array, from: Vector3, to: Vector3) -> void:
	if line.size() > 3:
		var start := _closest_index(line, from, 1, mini(line.size(), 24))
		for _i in start - 1:
			line.remove_at(1)
	if line.size() > 3:
		var stop := _closest_index(line, to, maxi(line.size() - 24, 1), line.size())
		line.resize(maxi(stop + 1, 2))


static func _closest_index(line: PackedVector3Array, point: Vector3, low: int, high: int) -> int:
	var best := INF
	var result := low
	for i in range(low, high):
		var gap := line[i].distance_squared_to(point)
		if gap < best:
			best = gap
			result = i
	return result
