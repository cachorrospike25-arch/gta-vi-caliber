class_name SidewalkWalk
extends RefCounted
## A stroll along the pavements: hands out the next point to walk to, turns
## the corner at the end of a block and sometimes crosses the street.

const STEP: float = 9.0
const CROSS_CHANCE: float = 0.3
const TYPES: Array[StringName] = [&"street", &"avenue", &"road"]

var edge: RoadEdge
var side: int = 1
var forward: bool = true
var along: float = 0.0
## Own line on the pavement, so people do not walk in single file.
var offset: float = 0.0

var _dice: RandomNumberGenerator


func _init(dice: RandomNumberGenerator) -> void:
	_dice = dice
	offset = dice.randf_range(-0.7, 0.7)


## Starts on the pavement nearest to a place. False when there is none.
func start_near(at: Vector3) -> bool:
	edge = null
	var found := MapLayout.roads().nearest_edge(at, 1)
	if found == null or found.type not in TYPES or found.sidewalk < 1.0:
		return false
	edge = found
	forward = _dice.randf() < 0.5
	along = clampf(edge.closest_distance(at), _end(edge.a), edge.length - _end(edge.b))
	var left := edge.sidewalk_point(-1, along).distance_squared_to(at)
	side = -1 if left < edge.sidewalk_point(1, along).distance_squared_to(at) else 1
	return edge.length > _end(edge.a) + _end(edge.b)


func point() -> Vector3:
	var across := edge.direction(along).cross(Vector3.UP).normalized()
	return edge.sidewalk_point(side, along) + across * offset


## The next point of the walk.
func advance() -> Vector3:
	var goal := edge.length - _end(edge.b) if forward else _end(edge.a)
	if absf(goal - along) < 1.0:
		_turn_corner()
		return point()
	along = move_toward(along, goal, STEP)
	return point()


func turn_round() -> void:
	forward = not forward


func _turn_corner() -> void:
	var here := point()
	var node := edge.b if forward else edge.a
	var options: Array = []
	for id in MapLayout.roads().edges_of_node(node):
		var next := MapLayout.roads().edges[id]
		if next.type not in TYPES or next.sidewalk < 1.0:
			continue
		var out := next.a == node
		var start := _end(node) if out else next.length - _end(node)
		if next.length < _end(next.a) + _end(next.b) + 2.0:
			continue
		for way: int in [-1, 1]:
			if next == edge and way == side:
				continue
			var gap := next.sidewalk_point(way, start).distance_to(here)
			options.append([gap, next, way, out, start])
	if options.is_empty():
		turn_round()
		return
	options.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	var pick: Array = options[0]
	if options.size() > 1 and _dice.randf() < CROSS_CHANCE:
		pick = options[1]
	edge = pick[1]
	side = pick[2]
	forward = pick[3]
	along = pick[4]


## Metres from a junction to where the pavements of the crossing road meet.
func _end(node: int) -> float:
	var widest := 0.0
	for id in MapLayout.roads().edges_of_node(node):
		var other := MapLayout.roads().edges[id]
		if edge == null or other != edge:
			widest = maxf(widest, other.width * 0.5 + other.sidewalk * 0.5)
	return widest
