class_name TrafficSpawner
extends RefCounted
## Finds places on the road for new ambient vehicles.

const END_ROOM: float = 14.0

var sim: TrafficSim


func _init(new_sim: TrafficSim) -> void:
	sim = new_sim


## A free spot between two distances from `center`: [lane, metres], or empty.
## Busy districts are chosen more often. `toward` turns the chosen direction
## to that point two times out of three.
func pick(center: Vector3, low: float, high: float, car: TrafficCar) -> Array:
	var dice := sim.random
	var radius := sqrt(lerpf(low * low, high * high, dice.randf()))
	var at := center + Vector3.RIGHT.rotated(Vector3.UP, dice.randf() * TAU) * radius
	var edge := sim.map.graph.nearest_edge(at, 1)
	if edge == null or not sim.map.is_open(edge.id):
		return []
	var region := MapLayout.region_at(at.x, at.z)
	if dice.randf() > 0.2 + float(region["car"]):
		return []
	var forward := dice.randf() < 0.5
	var lane := sim.map.road(edge, forward, dice.randi() % edge.lanes_per_direction)
	var s := lane.locate(at).x
	if lane.heading(s).dot(center - lane.place(s)) < 0.0 and dice.randf() < 0.4:
		lane = sim.map.road(edge, not forward, lane.index)
		s = lane.length - s
	var end := minf(lane.stop_at, lane.length) - car.nose - END_ROOM
	if end < car.tail + END_ROOM:
		return []
	s = clampf(s, car.tail + END_ROOM, end)
	var gap := lane.place(s).distance_to(center)
	if gap < low or gap > high:
		return []
	return [lane, s] if sim.has_space(lane, s, car, 7.0) else []


## Fills the surroundings at once (session start, tests). Returns how many
## cars were placed; `make` gives the next car or null.
func fill(center: Vector3, low: float, high: float, count: int, make: Callable) -> int:
	var placed := 0
	var car: TrafficCar = null
	for i in count * 14:
		if placed >= count:
			break
		# A car that found no spot tries the next one.
		if car == null:
			car = make.call()
		if car == null:
			break
		var spot := pick(center, low, high, car)
		if spot.is_empty():
			continue
		sim.add(car, spot[0], spot[1])
		car.speed = (spot[0] as TrafficLane).speed_at(spot[1]) * 0.7
		placed += 1
		car = null
	if car != null and is_instance_valid(car.body):
		car.body.dismiss_crew()
		car.body.free()
	return placed
