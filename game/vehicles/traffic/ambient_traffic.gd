class_name AmbientTraffic
extends RefCounted
## Shows the simulated traffic as vehicles around the player. Far from any
## trouble they follow their lanes as solid moving bodies; when the player
## is about to hit one, or takes it over, it becomes a real physical vehicle.

const NEAREST: float = 95.0
const FARTHEST: float = 230.0
const KEEP: float = 275.0
const SPAWN_SECONDS: float = 0.18
const SCAN_TICKS: int = 6
const SCAN_REACH: float = 75.0
const HONK_AFTER: float = 3.5

var sim: TrafficSim
var spawner: TrafficSpawner
## Vehicles that left the simulation and drive with real physics.
var loose: Array[Vehicle] = []

var _home: Node3D
var _wait: float = 0.0
var _tick: int = 0
var _wheels: Dictionary = {}
var _probe: BoxShape3D = BoxShape3D.new()


func _init(home: Node3D) -> void:
	_home = home
	sim = TrafficSim.new()
	sim.random.randomize()
	spawner = TrafficSpawner.new(sim)


## A model that fits the wealth of a region.
static func pick_model(dice: RandomNumberGenerator, region: Dictionary) -> StringName:
	var wealth: float = region.get("wealth", 0.5)
	var total := 0.0
	var options: Array[VehicleSpec] = []
	for spec in VehicleCatalog.all():
		if wealth >= spec.wealth_range.x - 0.1 and wealth <= spec.wealth_range.y + 0.1:
			if spec.traffic_weight > 0.0:
				options.append(spec)
				total += spec.traffic_weight
	var roll := dice.randf() * total
	for spec in options:
		roll -= spec.traffic_weight
		if roll <= 0.0:
			return spec.id
	return &"sedan"


func tick(delta: float, center: Vector3) -> void:
	_tick += 1
	sim.focus = center
	_scan(center)
	sim.step(delta)
	for i in range(sim.cars.size() - 1, -1, -1):
		_show(sim.cars[i], delta, center)
	_wait -= delta
	if _wait <= 0.0:
		_wait = SPAWN_SECONDS
		_balance(center)


func fill(center: Vector3) -> void:
	var count := _target(center)
	spawner.fill(center, 28.0, FARTHEST, count, func() -> TrafficCar: return _make(center))
	for car in sim.cars:
		_place(car)


func clear(center: Vector3, radius: float) -> void:
	for car: TrafficCar in sim.cars.duplicate():
		if car.front.distance_to(center) < radius:
			_drop(car)


func scare(center: Vector3, radius: float) -> void:
	for car in sim.cars:
		if car.front.distance_to(center) < radius:
			car.fear = 9.0


func _target(center: Vector3) -> int:
	var region := MapLayout.region_at(center.x, center.z)
	var share := TrafficRules.share_of(region, Clock.hour())
	var setting: Variant = Settings.value(&"traffic_density")
	return TrafficRules.target(
		int(Settings.value(&"quality")), 1.0 if setting == null else float(setting), share
	)


func _balance(center: Vector3) -> void:
	for car: TrafficCar in sim.cars.duplicate():
		if car.front.distance_to(center) > KEEP:
			_drop(car)
	for i in range(loose.size() - 1, -1, -1):
		var body := loose[i] if is_instance_valid(loose[i]) else null
		if body == null or body.player_owned:
			loose.remove_at(i)
		elif body.global_position.distance_to(center) > KEEP and not body.driven_by_player():
			loose.remove_at(i)
			body.dismiss_crew()
			body.queue_free()
	if sim.cars.size() >= _target(center):
		return
	var car := _make(center)
	var spot := spawner.pick(center, NEAREST, FARTHEST, car)
	if spot.is_empty():
		_discard(car)
		return
	sim.add(car, spot[0], spot[1])
	car.speed = (spot[0] as TrafficLane).speed_at(spot[1]) * 0.8
	_place(car)


func _make(center: Vector3) -> TrafficCar:
	var region := MapLayout.region_at(center.x, center.z)
	var body := VehicleFactory.create(pick_model(sim.random, region))
	var wealth: float = region.get("wealth", 0.5)
	body.crew = AmbientDriver.random(wealth, &"civilian", sim.random)
	var car := TrafficCar.new()
	car.body = body
	var spots := body.visual.model.spots("wheels")
	var axles := Vector2(INF, -INF)
	for spot: Vector3 in spots:
		axles = Vector2(minf(axles.x, spot.z), maxf(axles.y, spot.z))
	car.size_up(body.spec.size.z, -axles.x, axles.y - axles.x, body.spec.size.x)
	car.temper = sim.random.randf_range(0.82, 1.08)
	car.pep = sim.random.randf_range(1.6, 2.6)
	return car


## Puts the finished vehicle into the world.
func _place(car: TrafficCar) -> void:
	if car.body.is_inside_tree():
		return
	car.body.set_kinematic()
	_home.add_child(car.body)
	car.body.global_transform = _pose(car)
	car.body.set_headlights(Clock.is_night())


func _discard(car: TrafficCar) -> void:
	car.body.dismiss_crew()
	car.body.free()


func _drop(car: TrafficCar) -> void:
	sim.remove(car)
	_wheels.erase(car.id)
	if is_instance_valid(car.body):
		car.body.dismiss_crew()
		car.body.queue_free()


func _pose(car: TrafficCar) -> Transform3D:
	var way := car.forward()
	var reach := car.tail - (car.nose + car.tail) * 0.5
	return Transform3D(Basis.looking_at(way, Vector3.UP), car.front - way * reach)


func _show(car: TrafficCar, delta: float, center: Vector3) -> void:
	var body := car.body
	if not is_instance_valid(body):
		sim.remove(car)
		return
	if body.mode != Vehicle.Mode.KINEMATIC or body.health <= 0.0 or body.crew == null:
		_let_go(car)
		return
	var gap := car.front.distance_to(center)
	if gap > 130.0 and (_tick + car.id) % 3 != 0:
		return
	body.global_transform = _pose(car)
	if gap > 75.0:
		return
	if _about_to_crash(car):
		release(car)
		return
	var roll: float = _wheels.get(car.id, 0.0) + car.speed * delta / 0.32
	_wheels[car.id] = fmod(roll, TAU)
	if body.visual.is_near:
		_turn_wheels(car, roll)
	body.lamps.brake = 1.0 if car.push < -0.8 or car.speed < 0.2 else 0.0
	body.lamps.indicator = car.indicator()
	body.lamps.tick(delta)
	if car.held == &"person" and car.stopped > HONK_AFTER:
		car.stopped = -sim.random.randf_range(2.0, 7.0)
		body.horn()


func _turn_wheels(car: TrafficCar, roll: float) -> void:
	var body := car.body
	var spots := body.visual.model.spots("wheels")
	var ahead := car.lane.heading(car.s)
	var steer := car.forward().signed_angle_to(ahead, Vector3.UP)
	for i in spots.size():
		var spot: Vector3 = spots[i]
		body.visual.set_wheel(i, spot.y, clampf(steer, -0.6, 0.6) if spot.z < 0.0 else 0.0, -roll)


## True when a physical vehicle of the player closes in on this one.
func _about_to_crash(car: TrafficCar) -> bool:
	var other := Game.player.vehicle if Game.player != null else null
	if other == null or other.mode != Vehicle.Mode.PHYSICAL:
		return false
	var between := car.body.global_position - other.global_position
	var reach := (other.spec.size.z + car.nose + car.tail) * 0.5
	var closing := (other.linear_velocity - car.forward() * car.speed).dot(between.normalized())
	if closing < 1.5:
		return false
	return between.length() < reach * 0.8 + 0.6 + closing * 0.12


## Hands a vehicle over to physics; its driver brakes, then drives on.
func release(car: TrafficCar) -> void:
	var body := car.body
	var way := car.forward()
	var speed := car.speed
	_let_go(car)
	body.set_physical()
	body.linear_velocity = way * speed
	var pilot := RoadPilot.attach(body, body.global_position + way * 60.0, &"calm")
	pilot.wanders = true
	pilot.pause(sim.random.randf_range(2.0, 5.0))


func _let_go(car: TrafficCar) -> void:
	sim.remove(car)
	_wheels.erase(car.id)
	loose.append(car.body)


## Looks for people and strange vehicles in front of the closest cars.
func _scan(center: Vector3) -> void:
	var own: Array[RID] = []
	for car in sim.cars:
		if is_instance_valid(car.body):
			own.append(car.body.get_rid())
	var space := _home.get_world_3d().direct_space_state
	for car in sim.cars:
		if (_tick + car.id) % SCAN_TICKS != 0 or not is_instance_valid(car.body):
			continue
		if car.front.distance_to(center) > SCAN_REACH:
			car.obstacle = INF
			continue
		var reach := 5.0 + car.speed * 1.5
		_probe.size = Vector3(car.width * 0.95, 0.9, 0.4)
		var way := car.forward()
		var from := car.front + way * (car.nose + 0.3) + Vector3.UP * 0.85
		var query := PhysicsShapeQueryParameters3D.new()
		query.shape = _probe
		query.transform = Transform3D(Basis.looking_at(way, Vector3.UP), from)
		query.motion = car.ahead(car.nose + reach)[0] + Vector3.UP * 0.85 - from
		query.collision_mask = Layers.PLAYER | Layers.NPC | Layers.VEHICLE
		query.exclude = own
		var share := space.cast_motion(query)[0]
		car.obstacle = INF if share >= 1.0 else share * reach
