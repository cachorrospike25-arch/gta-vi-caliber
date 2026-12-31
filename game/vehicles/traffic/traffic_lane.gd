class_name TrafficLane
extends RefCounted
## One line vehicles drive along: a lane of a road, or a turn through a
## junction. Distances are metres from its start, in driving direction.
## Lanes of the same road share the centre line and differ in `side`.

## Road this lane belongs to; null for a turn.
var edge: RoadEdge = null
var forward: bool = true
## 0 is next to the middle of the road.
var index: int = 0
## Junction the lane leads to, or the one a turn crosses.
var node: int = -1
## Only for turns: the lanes it joins and the angle, + left (radians).
var from: TrafficLane = null
var to: TrafficLane = null
var angle: float = 0.0

## Metres to the right of the line where vehicles drive.
var side: float = 0.0
var points: PackedVector3Array
## Unit vectors to the right of the line at every point.
var rights: PackedVector3Array
var marks: PackedFloat32Array
## Highest sensible speed at every point: bends ahead included.
var speeds: PackedFloat32Array
var length: float = 0.0
var limit: float = 12.0
## Where a front bumper waits for the junction, INF when nobody waits here.
var stop_at: float = INF

## Traffic on it right now, in no particular order.
var cars: Array[TrafficCar] = []
## Stretches lent to oncoming traffic: Vector3(from, to, id of the borrower).
var lent: Array[Vector3] = []


func is_turn() -> bool:
	return edge == null


## Sets the line and everything derived from it.
func lay(line: PackedVector3Array, across: PackedVector3Array) -> void:
	points = line
	rights = across
	marks = PackedFloat32Array([0.0])
	for i in range(1, line.size()):
		marks.append(marks[-1] + line[i - 1].distance_to(line[i]))
	length = marks[-1]


## Index of the piece that holds `distance`; `hint` is the last answer.
func piece(distance: float, hint: int = 0) -> int:
	var last := marks.size() - 2
	if hint <= last and marks[hint] <= distance and distance <= marks[hint + 1]:
		return hint
	return clampi(marks.bsearch(distance) - 1, 0, last)


## Point on the lane, `shift` metres right of where vehicles normally drive.
func place(distance: float, shift: float = 0.0) -> Vector3:
	var i := piece(distance)
	var span := marks[i + 1] - marks[i]
	var t := clampf((distance - marks[i]) / span, 0.0, 1.0) if span > 0.0 else 0.0
	return points[i].lerp(points[i + 1], t) + rights[i].lerp(rights[i + 1], t) * (side + shift)


func heading(distance: float) -> Vector3:
	var i := piece(distance)
	return points[i].direction_to(points[i + 1])


func speed_at(distance: float) -> float:
	var i := piece(distance)
	var span := marks[i + 1] - marks[i]
	var t := clampf((distance - marks[i]) / span, 0.0, 1.0) if span > 0.0 else 0.0
	return lerpf(speeds[i], speeds[i + 1], t)


## Closest spot between two distances: x along, y metres right of the lane.
func locate(at: Vector3, low: float = 0.0, high: float = INF) -> Vector2:
	var best := INF
	var result := Vector2(low, 0.0)
	for i in range(piece(low), marks.size() - 1):
		if marks[i] > high:
			break
		var way := points[i + 1] - points[i]
		var size := maxf(marks[i + 1] - marks[i], 0.001)
		way /= size
		var gap := at - points[i]
		var along := clampf(gap.x * way.x + gap.z * way.z, 0.0, size)
		var off := gap - way * along
		var flat := off.x * off.x + off.z * off.z
		if flat < best:
			best = flat
			result.x = marks[i] + along
			result.y = off.x * rights[i].x + off.z * rights[i].z - side
	return result
