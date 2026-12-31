class_name TrafficSim
extends RefCounted
## The ambient traffic as pure data: cars on lanes, drivers that look around
## several times per second, junctions handed out by JunctionDesk. Knows
## nothing about nodes, so tests can run it faster than real time.

const LOOK_SECONDS: float = 0.1
const FAR_LOOK_SECONDS: float = 0.2
## Bumper gaps wanted before moving into the next lane.
const MERGE_AHEAD: float = 9.0
const MERGE_BEHIND: float = 7.0

var map: LaneMap
var cars: Array[TrafficCar] = []
var random: RandomNumberGenerator = RandomNumberGenerator.new()
## Seconds since the start.
var now: float = 0.0
## Clock of the traffic lights: the one the lamps on the street use.
var light_time: float = 0.0
## True while light_time follows real time; tests switch it off.
var real_lights: bool = true
## Cars farther than this from `focus` look around less often.
var focus: Vector3 = Vector3.ZERO

var _desks: Dictionary = {}


func _init(new_map: LaneMap = null) -> void:
	map = new_map if new_map != null else LaneMap.new()


# --- cars ------------------------------------------------------------------------------


## Is there space for a car at `s`, with `margin` metres free on both ends?
func has_space(lane: TrafficLane, s: float, car: TrafficCar, margin: float) -> bool:
	for other in lane.cars:
		if other.s - other.tail < s + car.nose + margin:
			if other.s + other.nose > s - car.tail - margin:
				return false
	for borrowed in lane.lent:
		if borrowed.x < s + car.nose + margin and borrowed.y > s - car.tail - margin:
			return false
	return true


func add(car: TrafficCar, lane: TrafficLane, s: float) -> void:
	car.lane = lane
	car.s = s
	car.shift = 0.0
	car.shift_goal = 0.0
	car.path.clear()
	_plan(car)
	car.settle()
	car.look_at = now
	car.last_look = now
	car.room = 0.0
	_admit(car, lane)
	cars.append(car)


func remove(car: TrafficCar) -> void:
	car.leave_lanes()
	end_detour(car)
	var on := desk(car.lane.node)
	on.release(car)
	if car.desk != null:
		car.desk.release(car)
		car.desk = null
	car.granted = false
	cars.erase(car)


func desk(node: int) -> JunctionDesk:
	if not _desks.has(node):
		_desks[node] = JunctionDesk.new(node, map)
	return _desks[node]


## Cars behind learn at once that the space ahead of them got shorter.
func _admit(car: TrafficCar, lane: TrafficLane) -> void:
	lane.cars.append(car)
	for other in lane.cars:
		if other != car and other.s < car.s:
			other.room = minf(other.room, car.s - car.tail - other.s - other.nose - 0.4)


# --- time --------------------------------------------------------------------------------


func step(delta: float) -> void:
	now += delta
	light_time = Time.get_ticks_msec() / 1000.0 if real_lights else light_time + delta
	for car in cars:
		if now >= car.look_at:
			var near := car.front.distance_squared_to(focus) < 14400.0
			look(car, now - car.last_look)
			car.last_look = now
			car.look_at = now + (LOOK_SECONDS if near else FAR_LOOK_SECONDS)
		car.advance(delta)


## The driver looks around and decides how hard to press which pedal.
func look(car: TrafficCar, delta: float) -> void:
	_plan(car)
	car.held = &""
	car.room = TrafficCar.LOOK
	car.fear = maxf(car.fear - delta, 0.0)
	var wanted := _wanted_speed(car)
	var push := TrafficRules.cruise(car.speed, wanted, car.pep)
	_find_leader(car)
	if car.leader_gap < TrafficCar.LOOK:
		var lead := car.leader.speed if car.leader != null else 0.0
		push = minf(push, TrafficRules.follow(car.speed, car.leader_gap, lead, car.pep))
		car.room = minf(car.room, car.leader_gap - 0.4)
		if car.leader_gap < TrafficRules.STAND_GAP + 1.0 and lead < 0.5:
			car.held = &"queue"
	if car.obstacle < TrafficCar.LOOK:
		push = minf(push, TrafficRules.follow(car.speed, car.obstacle, 0.0, car.pep))
		car.room = minf(car.room, maxf(car.obstacle - 0.7, 0.0))
		car.held = &"person"
	push = minf(push, _heed_junction(car))
	_change_lane(car, wanted, delta)
	car.push = maxf(push, -TrafficRules.HARD_BRAKE)
	if push > car.push - 0.01 and push > 0.0:
		car.push = minf(push, maxf(car.push, 0.0) + 6.0 * delta + 0.4)
	if car.speed < 0.25:
		car.stopped += delta
		if not car.lane.is_turn() and car.lane.stop_at - car.s - car.nose < 4.0:
			car.waiting += delta
	else:
		car.stopped = 0.0
		if car.speed > 1.5:
			car.waiting = 0.0


func _wanted_speed(car: TrafficCar) -> float:
	var lane := car.lane
	var pace := lane.speed_at(car.s)
	var legal := lane.limit * car.temper * (1.45 if car.fear > 0.0 else 1.0)
	pace = legal if pace > lane.limit - 0.1 else minf(pace, legal)
	if not car.path.is_empty():
		var next: float = car.path[0].speeds[0]
		pace = minf(pace, sqrt(next * next + 2.0 * LaneMap.EASE * maxf(car.rest(), 0.0)))
	return pace


# --- the way -------------------------------------------------------------------------------


## Keeps at least one junction planned ahead.
func _plan(car: TrafficCar) -> void:
	var last := car.lane if car.path.is_empty() else car.path[-1]
	if last.is_turn():
		car.path.append(last.to)
		last = last.to
	if car.path.size() < 2:
		var turn := choose_turn(last)
		if turn != null:
			car.path.append(turn)
			car.path.append(turn.to)


## Picks where to go at the end of a lane: mostly straight on, rather along
## big roads, never into a dead end.
func choose_turn(lane: TrafficLane) -> TrafficLane:
	var options := map.turns(lane)
	var total := 0.0
	var weights := PackedFloat32Array()
	for turn: TrafficLane in options:
		var weight := 1.0 if absf(turn.angle) <= LaneMap.AHEAD_ANGLE else 0.42
		if turn.to.edge.type in [&"avenue", &"highway"]:
			weight *= 1.5
		if not map.is_open(turn.to.edge.id):
			weight = 0.0
		weights.append(weight)
		total += weight
	if options.is_empty() or total <= 0.0:
		return null
	var roll := random.randf() * total
	for i in options.size():
		roll -= weights[i]
		if roll <= 0.0 and weights[i] > 0.0:
			return options[i]
	return options[-1]


# --- others ----------------------------------------------------------------------------------


## Nearest vehicle ahead on the planned way. Sets leader and leader_gap.
func _find_leader(car: TrafficCar) -> void:
	car.leader = null
	car.leader_gap = INF
	var bumper := car.s + car.nose
	for other in car.lane.cars:
		if other.s > car.s or other.s == car.s and other.id < car.id:
			_note_leader(car, other, other.s - other.tail - bumper)
	var start: TrafficLane = car.lane.from if car.lane.is_turn() else car.lane
	var mine: TrafficLane = car.lane if car.lane.is_turn() else null
	if mine == null and not car.path.is_empty() and car.rest() < 30.0:
		mine = car.path[0]
	if mine != null:
		# Others that left the same lane and have not cleared the way yet.
		var base := 0.0 if car.lane.is_turn() else car.lane.length
		for turn: TrafficLane in map.turns(start):
			if turn == mine:
				continue
			for other in turn.cars:
				var back := other.s - other.tail
				if base + other.s > car.s and back < map.parting(turn, mine):
					_note_leader(car, other, base + back - bumper)
	var run := car.lane.length
	for next in car.path:
		if run - bumper > TrafficCar.LOOK:
			break
		for other in next.cars:
			if other != car:
				_note_leader(car, other, run + other.s - other.tail - bumper)
		for borrowed in next.lent:
			_note_leader(car, null, run + borrowed.x - bumper)
		run += next.length
	for borrowed in car.lane.lent:
		if borrowed.x > bumper:
			_note_leader(car, null, borrowed.x - bumper)


func _note_leader(car: TrafficCar, other: TrafficCar, gap: float) -> void:
	if gap < car.leader_gap:
		car.leader_gap = gap
		car.leader = other


## Stop line of the next junction: asks for the way in time and brakes for
## the line as long as the answer is no.
func _heed_junction(car: TrafficCar) -> float:
	if car.lane.is_turn() or car.path.is_empty():
		return INF
	if car.lane.stop_at == INF:
		car.granted = true
		return INF
	if car.granted:
		return INF
	var gap := car.lane.stop_at - car.s - car.nose
	var reach := car.speed * car.speed / (2.0 * TrafficRules.EASY_BRAKE) + 9.0
	if gap > reach:
		return INF
	if car.since < 0.0:
		car.since = now
	var at := desk(car.lane.node)
	if at.ask(car, self):
		car.granted = true
		car.desk = at
		return INF
	car.room = minf(car.room, gap)
	return TrafficRules.halt(car.speed, gap, car.pep)


# --- lane changes ------------------------------------------------------------------------------


## Moves over when the lane beside it is clearly better.
func _change_lane(car: TrafficCar, wanted: float, delta: float) -> void:
	var lane := car.lane
	if lane.is_turn() or lane.edge.lanes_per_direction < 2:
		car.slow_time = 0.0
		return
	var slowed := car.leader_gap < 28.0 and car.speed < wanted - 2.5
	car.slow_time = car.slow_time + delta if slowed else 0.0
	if car.slow_time < 1.8 or car.granted or car.old_lane != null or car.shift != 0.0:
		return
	if car.s < car.tail + 2.0 or lane.stop_at - car.s < 34.0:
		return
	var beside := map.road(lane.edge, lane.forward, 1 - mini(lane.index, 1))
	var free := INF
	for other in beside.cars:
		var gap := other.s - other.tail - car.s - car.nose
		if other.s >= car.s:
			free = minf(free, gap)
			if gap < MERGE_AHEAD:
				return
		else:
			var behind := car.s - car.tail - other.s - other.nose
			if behind < MERGE_BEHIND + maxf(other.speed - car.speed, 0.0) * 2.5:
				return
	if free < car.leader_gap + 10.0 or not beside.lent.is_empty():
		return
	move_over(car, beside)


## Starts a lane change: from now on the car counts on both lanes.
func move_over(car: TrafficCar, beside: TrafficLane) -> void:
	car.old_lane = car.lane
	car.shift = car.lane.side - beside.side
	car.shift_goal = 0.0
	car.lane = beside
	_admit(car, beside)
	car.path.clear()
	car.slow_time = 0.0
	_plan(car)


func end_detour(car: TrafficCar) -> void:
	if car.detour_lane != null:
		for i in range(car.detour_lane.lent.size() - 1, -1, -1):
			if int(car.detour_lane.lent[i].z) == car.id:
				car.detour_lane.lent.remove_at(i)
	car.detour_lane = null
	car.detour_end = -1.0
	car.shift_goal = 0.0
