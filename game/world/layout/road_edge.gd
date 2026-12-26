class_name RoadEdge
extends RefCounted
## One stretch of road between two graph nodes. Traffic keeps to the right.

var id: int = -1
var a: int = -1
var b: int = -1
## &"avenue", &"street", &"highway", &"road", &"dirt"
var type: StringName = &"street"
var name: String = ""
## Asphalt width, kerb to kerb (m).
var width: float = 14.0
## Sidewalk width on each side; 0 when there is none.
var sidewalk: float = 4.0
var lanes_per_direction: int = 1
var lane_width: float = 3.4
## m/s
var speed_limit: float = 13.9
## Centre line from node a to node b, on the road surface.
var points: PackedVector3Array = PackedVector3Array()
var length: float = 0.0

var _cumulative: PackedFloat32Array = PackedFloat32Array()


func finalize() -> void:
	_cumulative = PackedFloat32Array([0.0])
	length = 0.0
	for i in range(1, points.size()):
		length += points[i - 1].distance_to(points[i])
		_cumulative.append(length)


func other(node: int) -> int:
	return b if node == a else a


## Point on the centre line, `distance` metres from node a.
func sample(distance: float) -> Vector3:
	var i := _segment(distance)
	var span := _cumulative[i + 1] - _cumulative[i]
	var t := 0.0 if span <= 0.0 else clampf((distance - _cumulative[i]) / span, 0.0, 1.0)
	return points[i].lerp(points[i + 1], t)


## Unit direction from a to b at `distance`.
func direction(distance: float) -> Vector3:
	var i := _segment(distance)
	return points[i].direction_to(points[i + 1])


## Centre of a lane. forward: travelling a->b. lane 0 is next to the middle.
## `distance` is always measured from node a.
func lane_point(forward: bool, lane: int, distance: float) -> Vector3:
	var along := direction(distance)
	if not forward:
		along = -along
	var right := along.cross(Vector3.UP).normalized()
	var median := 0.6 if type == &"avenue" or type == &"highway" else 0.0
	return sample(distance) + right * (median + lane_width * (float(lane) + 0.5))


## Middle of the sidewalk. side: +1 right of a->b, -1 left.
func sidewalk_point(side: int, distance: float) -> Vector3:
	var right := direction(distance).cross(Vector3.UP).normalized()
	return sample(distance) + right * float(side) * (width * 0.5 + maxf(sidewalk, 1.5) * 0.5)


## Distance from a of the centre-line point closest to `position` (XZ).
func closest_distance(position: Vector3) -> float:
	var best := INF
	var result := 0.0
	var point := Vector2(position.x, position.z)
	for i in points.size() - 1:
		var from := Vector2(points[i].x, points[i].z)
		var to := Vector2(points[i + 1].x, points[i + 1].z)
		var near := Geometry2D.get_closest_point_to_segment(point, from, to)
		var gap := near.distance_squared_to(point)
		if gap < best:
			best = gap
			var span := from.distance_to(to)
			var t := 0.0 if span <= 0.0 else from.distance_to(near) / span
			result = lerpf(_cumulative[i], _cumulative[i + 1], t)
	return result


func _segment(distance: float) -> int:
	if points.size() <= 2:
		return 0
	var i := _cumulative.bsearch(clampf(distance, 0.0, length)) - 1
	return clampi(i, 0, points.size() - 2)
