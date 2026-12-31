class_name JunctionDesk
extends RefCounted
## Hands out one junction to the traffic. A car asks before the stop line and
## gets the way when no turn in use crosses its own, its light allows it, the
## road behind the junction has room, and nobody with priority is close.
## What is handed out never overlaps, so ambient cars cannot meet here.

## Standing longer than this at the line gives anyone priority.
const PATIENCE: float = 7.0
const CLAIM: int = 20
const ROOM_AHEAD: float = 2.5

var node: int = -1
var map: LaneMap
## Cars that may cross, or are crossing -> their turn.
var granted: Dictionary = {}

var _lights: bool = false
var _straight: Dictionary = {}


func _init(new_node: int, new_map: LaneMap) -> void:
	node = new_node
	map = new_map
	_lights = map.graph.has_signals(node)


## Tries to get the way for the car's next turn. Sets car.held to the reason
## when it has to wait: &"signal", &"exit" or &"yield".
func ask(car: TrafficCar, sim: TrafficSim) -> bool:
	var turn: TrafficLane = car.path[0]
	var gap := car.lane.stop_at - car.s - car.nose
	if _lights:
		var light := map.graph.signal_state(node, car.lane.edge, sim.light_time)
		var can_stop := car.speed * car.speed < 2.0 * 3.2 * maxf(gap, 0.0)
		if light == &"red" or light == &"yellow" and can_stop:
			car.held = &"signal"
			return false
	if not _has_room(turn.to, car):
		car.held = &"exit"
		return false
	for other: TrafficCar in granted:
		if map.clash(granted[other], turn):
			car.held = &"yield"
			return false
	car.rank = _rank_of(car, gap)
	if _must_yield(car, turn, gap, sim):
		car.held = &"yield"
		return false
	car.held = &""
	granted[car] = turn
	return true


func release(car: TrafficCar) -> void:
	granted.erase(car)


func _rank_of(car: TrafficCar, gap: float) -> int:
	if car.waiting > PATIENCE and gap < 4.0:
		return CLAIM
	var lane := car.lane
	if not _straight.has(lane):
		_straight[lane] = false
		for turn: TrafficLane in map.turns(lane):
			if absf(turn.angle) <= LaneMap.AHEAD_ANGLE:
				_straight[lane] = true
	return TrafficRules.rank(car.path[0], not _straight[lane])


## Is somebody with priority too close to go in front of?
func _must_yield(car: TrafficCar, turn: TrafficLane, gap: float, sim: TrafficSim) -> bool:
	var way_out := gap + car.nose + turn.length + car.tail + 6.0
	var needed := TrafficRules.travel_time(way_out, car.speed, car.pep, turn.limit) + 0.6
	for lane: TrafficLane in map.inbound(node):
		if lane == car.lane or lane.cars.is_empty():
			continue
		var light: StringName = &"none"
		if _lights:
			light = map.graph.signal_state(node, lane.edge, sim.light_time)
			if light == &"red":
				continue
		for other in lane.cars:
			if other.path.is_empty() or other.granted or other.lane != lane:
				continue
			var theirs := lane.stop_at - other.s - other.nose
			if theirs > 90.0 or not map.clash(other.path[0], turn):
				continue
			if theirs / maxf(other.speed, 5.0) > needed:
				continue
			if _goes_first(other, car, theirs):
				return true
	return false


func _goes_first(other: TrafficCar, car: TrafficCar, gap: float) -> bool:
	if other.held == &"exit" or gap > 12.0 and other.speed < 1.0:
		return false
	var theirs := _rank_of(other, gap)
	if theirs != car.rank:
		return theirs > car.rank
	if other.since < 0.0:
		return false
	return other.since < car.since or other.since == car.since and other.id < car.id


## Room for the whole car behind the junction, others on their way counted.
func _has_room(lane: TrafficLane, car: TrafficCar) -> bool:
	var free := lane.length
	var last_speed := 20.0
	for other in lane.cars:
		var back := other.s - other.tail
		if back < free:
			free = back
			last_speed = other.speed
	for other: TrafficCar in granted:
		if (granted[other] as TrafficLane).to == lane and other.lane != lane:
			free -= other.nose + other.tail + ROOM_AHEAD
	# A leader on the move makes the room while this car crosses.
	return free + last_speed * 1.5 > car.nose + car.tail + ROOM_AHEAD
