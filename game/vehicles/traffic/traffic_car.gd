class_name TrafficCar
extends RefCounted
## One vehicle of the ambient traffic as plain data: where it is on which
## lane, how fast, and what its driver intends. TrafficSim moves it;
## AmbientTraffic shows it. Its front axle follows the lane and the rear axle
## is pulled along, which steers it like a real vehicle.
##
## `room` is the distance that is certainly free. It is worked out when the
## driver looks around (several times per second) and used up while driving;
## leaders only move forward, so cars can never touch between two looks.

const LOOK: float = 75.0
const LANE_WIDTH_SHIFT: float = 1.6

static var _next_id: int = 1

var id: int = 0
var lane: TrafficLane = null
## Front axle, metres along the lane.
var s: float = 0.0
## What comes after the lane: turn, road, turn...
var path: Array[TrafficLane] = []
var speed: float = 0.0
## Acceleration chosen at the last look (m/s^2).
var push: float = 0.0
var room: float = 0.0
## Metres right of the lane, while changing lanes or passing something.
var shift: float = 0.0
var shift_goal: float = 0.0
## Lane being left during a lane change; the car counts on both.
var old_lane: TrafficLane = null

## Bumpers measured from the front axle, distance between axles, width.
var nose: float = 0.85
var tail: float = 3.6
var axles: float = 2.6
var width: float = 1.8
## Character: share of the legal speed and acceleration (m/s^2).
var temper: float = 1.0
var pep: float = 2.0

## The junction ahead is reserved for this car.
var granted: bool = false
var rank: int = 0
## Moment it came close enough to ask for the junction, -1 = not yet.
var since: float = -1.0
## Seconds standing at the stop line, and standing at all.
var waiting: float = 0.0
var stopped: float = 0.0
## Why it does not go on: &"signal", &"yield", &"exit", &"queue", &"person",
## &"vehicle", &"oncoming" or &"".
var held: StringName = &""
## Car directly ahead at the last look.
var leader: TrafficCar = null
var leader_gap: float = INF
## Free metres to something that takes no part in the simulation (a person,
## the player's vehicle), INF when the way is clear. Set by AmbientTraffic.
var obstacle: float = INF

var front: Vector3 = Vector3.ZERO
var rear: Vector3 = Vector3.ZERO
var look_at: float = 0.0
var last_look: float = 0.0
var slow_time: float = 0.0
var desk: JunctionDesk = null
## Going round something: metres along the lane where it ends, else -1.
var detour_end: float = -1.0
var detour_lane: TrafficLane = null
## Seconds of hurry left after a scare.
var fear: float = 0.0
## The vehicle shown for it, null in tests.
var body: Vehicle = null


func _init() -> void:
	id = _next_id
	_next_id += 1


func size_up(length: float, front_axle: float, wheelbase: float, breadth: float) -> void:
	nose = length * 0.5 - front_axle
	tail = length * 0.5 + front_axle
	axles = wheelbase
	width = breadth


## Puts the axles on the lane at `s`.
func settle() -> void:
	front = lane.place(s, shift)
	rear = front - lane.heading(s) * axles


## Moves along for one tick. False when it stood still.
func advance(delta: float) -> bool:
	speed = clampf(speed + push * delta, 0.0, 45.0)
	var step := speed * delta
	if step > room:
		step = maxf(room, 0.0)
		speed = step / delta
	room -= step
	if shift != shift_goal:
		var rate := clampf(speed * 0.22, 0.0, 1.9)
		shift = move_toward(shift, shift_goal, rate * delta)
	elif step == 0.0:
		return false
	s += step
	while s > lane.length and not path.is_empty():
		_next_lane()
	if desk != null and desk.node != lane.node and s > tail:
		desk.release(self)
		desk = null
	if old_lane != null and absf(shift) < 0.7:
		old_lane.cars.erase(self)
		old_lane = null
	front = lane.place(s, shift)
	rear = front - rear.direction_to(front) * axles
	return true


func _next_lane() -> void:
	leave_lanes()
	s -= lane.length
	lane = path.pop_front()
	lane.cars.append(self)
	since = -1.0
	waiting = 0.0
	if lane.is_turn():
		granted = false


## Takes the car off every lane it counts on.
func leave_lanes() -> void:
	lane.cars.erase(self)
	if old_lane != null:
		old_lane.cars.erase(self)
		old_lane = null


## Metres still to go to the end of the current lane.
func rest() -> float:
	return lane.length - s


## Point `distance` metres ahead of the front axle on the planned way:
## [position, lane, distance on that lane].
func ahead(distance: float) -> Array:
	var on := lane
	var at := s + distance
	for next in path:
		if at <= on.length:
			break
		at -= on.length
		on = next
	return [on.place(at), on, at]


## -1 left, 1 right, 0 none.
func indicator() -> int:
	if absf(shift_goal - shift) > 0.4:
		return 1 if shift_goal > shift else -1
	var turn: TrafficLane = lane if lane.is_turn() else null
	if turn == null and not path.is_empty() and rest() < 45.0:
		turn = path[0]
	if turn == null or absf(turn.angle) < LaneMap.AHEAD_ANGLE:
		return 0
	return -1 if turn.angle > 0.0 else 1


func forward() -> Vector3:
	return rear.direction_to(front)
