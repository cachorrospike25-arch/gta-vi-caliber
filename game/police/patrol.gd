class_name Patrol
extends Node
## One patrol car and its two officers: cruises, gives chase, stops beside
## the suspect, gets out, runs after them, arrests or returns fire, and
## climbs back in when the suspect drives away.

const STOP_AT: float = 16.0
const RETURN_AT: float = 60.0
const GRAB: float = 1.9
const GRAB_SECONDS: float = 1.1
const THINK_SECONDS: float = 0.3
const SIGHT: float = 75.0
const SIGHT_ON_FOOT: float = 55.0
## From this level on the officers use their sidearms.
const ARMED_LEVEL: int = 3
const ORDERS: PackedStringArray = [
	"Guarda Civil! Parado!", "Mãos à mostra!", "Não corre!", "No chão, agora!"
]

var car: Vehicle
var look: PatrolLook
var officers: Array[Npc] = []
var is_cruising: bool = false
## Seconds of a chase spent going nowhere (wedged in traffic).
var stuck_seconds: float = 0.0

var _pilot: RoadPilot
var _think: float = 0.0
var _retarget: float = 0.0
var _hold: float = 0.0
var _shout: float = 0.0
var _dice: RandomNumberGenerator = RandomNumberGenerator.new()


static func create(home: Node3D, at: Transform3D, dice: RandomNumberGenerator) -> Patrol:
	var patrol := Patrol.new()
	patrol._dice.seed = dice.randi()
	var vehicle := Game.traffic.spawn_persistent(
		&"police", at.origin, at.basis.get_euler().y, PatrolLook.PAINT.duplicate()
	)
	vehicle.locked = false
	vehicle.crew = AmbientDriver.random(0.5, &"police", dice)
	patrol.car = vehicle
	patrol.look = PatrolLook.fit(vehicle)
	home.add_child(patrol)
	return patrol


func cruise(goal: Vector3) -> void:
	is_cruising = true
	look.set_alarm(false)
	_pilot = RoadPilot.attach(car, goal, &"calm")
	_pilot.wanders = true


func chase() -> void:
	is_cruising = false
	look.set_alarm(true)
	_retarget = 0.0


func is_lost() -> bool:
	return not is_instance_valid(car) or car.health <= 0.0 or car.driven_by_player()


func position() -> Vector3:
	return car.global_position if is_instance_valid(car) else Vector3.INF


## Drove off the part of the world that is solid right now.
func is_off_the_map() -> bool:
	if not is_instance_valid(car):
		return true
	return car.global_position.y < -4.0 or not Game.world.is_ready_at(car.global_position)


## Gone from the street with everybody in it.
func remove() -> void:
	for officer in officers:
		if is_instance_valid(officer):
			Game.population.dismiss(officer)
	if is_instance_valid(car) and not car.driven_by_player():
		car.queue_free()
	queue_free()


func _physics_process(delta: float) -> void:
	_think -= delta
	_retarget -= delta
	_shout -= delta
	if _think > 0.0 or Game.player == null:
		return
	_think = THINK_SECONDS
	officers = officers.filter(
		func(officer: Npc) -> bool: return is_instance_valid(officer) and officer.health > 0.0
	)
	_look_around()
	if Police.level <= 0 or Police.is_arresting:
		_stand_down()
	elif not is_cruising:
		_pursue()


# --- seeing ------------------------------------------------------------------


func _look_around() -> void:
	if Police.level <= 0:
		return
	if not is_lost() and _sees(car.global_position + Vector3.UP * 1.3, SIGHT):
		Police.spotted(Game.player.global_position)
		return
	for officer in officers:
		if _sees(officer.global_position + Vector3.UP * 1.6, SIGHT_ON_FOOT):
			Police.spotted(Game.player.global_position)
			return


func _sees(eye: Vector3, reach: float) -> bool:
	var player := Game.player
	var limit := (
		reach * (0.6 if player.is_crouching() else 1.0) * (0.75 if Clock.is_night() else 1.0)
	)
	var chest := player.global_position + Vector3.UP * (0.6 if player.is_crouching() else 1.2)
	if eye.distance_to(chest) > limit or player.water_depth > 1.7:
		return false
	var query := PhysicsRayQueryParameters3D.create(eye, chest, Layers.WORLD)
	return player.get_world_3d().direct_space_state.intersect_ray(query).is_empty()


# --- chasing -----------------------------------------------------------------


func _pursue() -> void:
	var goal := Game.player.global_position if Police.state == &"pursuit" else _search_spot()
	if officers.is_empty():
		if not is_lost():
			_drive(goal)
		return
	var suspect := Game.player
	var gap := INF
	for officer in officers:
		gap = minf(gap, officer.global_position.distance_to(suspect.global_position))
	var got_away := (
		gap > RETURN_AT or suspect.is_in_vehicle() and suspect.vehicle.speed_kmh() > 25.0
	)
	var team := officers.duplicate()
	for i in team.size():
		_command(team[i], goal, i, got_away)


func _search_spot() -> Vector3:
	return Police.last_seen + Vector3(_dice.randf_range(-40, 40), 0, _dice.randf_range(-40, 40))


func _drive(goal: Vector3) -> void:
	var gap := car.global_position.distance_to(Game.player.global_position)
	stuck_seconds = stuck_seconds + THINK_SECONDS if car.speed_kmh() < 4.0 and gap > 45.0 else 0.0
	var suspect_is_slow := not Game.player.is_in_vehicle() or Game.player.vehicle.speed_kmh() < 12.0
	if gap < STOP_AT and suspect_is_slow and Police.state == &"pursuit":
		if car.speed_kmh() < 14.0:
			_get_out()
		elif is_instance_valid(_pilot):
			_pilot.pause(0.6)
		return
	# Never runs a person over: brakes in time to stop beside them.
	var brakes_at := 9.0 + pow(car.speed_kmh() / 3.6, 2.0) / 11.0
	if gap < brakes_at and not Game.player.is_in_vehicle() and is_instance_valid(_pilot):
		if car.speed_kmh() > 12.0:
			_pilot.pause(0.35)
	if _retarget <= 0.0:
		_retarget = 1.6
		if is_instance_valid(_pilot) and _pilot.style == &"chase":
			_pilot.retarget(goal)
		else:
			_pilot = RoadPilot.attach(car, goal, &"chase")


func _get_out() -> void:
	if is_instance_valid(_pilot):
		_pilot.stop()
		_pilot = null
	var driver := car.crew
	car.dismiss_crew()
	for side in 2:
		var profile := (
			driver.profile
			if side == 0 and driver != null
			else PeopleMaker.make(_dice, &"police", 0.5)
		)
		var spot := car.door_position(side)
		spot.y = car.global_position.y + 0.2
		var officer := Game.population.spawn_persistent(profile, spot, car.global_rotation.y)
		officer.set_scripted(true)
		officer.health = 130.0
		officers.append(officer)


func _command(officer: Npc, goal: Vector3, index: int, got_away: bool) -> void:
	var gun := NpcCombat.of(officer)
	if got_away and not is_lost():
		if gun != null:
			gun.disengage()
		officer.go_to(car.door_position(index), 5.2)
		if officer.global_position.distance_to(car.global_position) < 3.4:
			_climb_in(officer)
		return
	var suspect := Game.player
	var gap := officer.global_position.distance_to(suspect.global_position)
	var shoots := Police.level >= ARMED_LEVEL and Police.state == &"pursuit"
	if shoots and gun == null:
		gun = NpcCombat.attach(officer, &"maresia", 0.25 + 0.1 * Police.level)
	if shoots and gap > GRAB:
		gun.engage(suspect)
		var keep := 12.0 + index * 4.0
		if gap > keep or not gun.can_see_target():
			officer.go_to(goal, 4.8)
		else:
			officer.go_to(officer.global_position, 0.0)
		return
	if gun != null:
		gun.disengage()
	if gap < 16.0 and _shout <= 0.0:
		_shout = _dice.randf_range(4.0, 8.0)
		officer.say(ORDERS[_dice.randi() % ORDERS.size()])
	if gap > GRAB:
		_hold = maxf(_hold - THINK_SECONDS * 0.5, 0.0)
		officer.go_to(goal, 5.6)
		return
	officer.go_to(officer.global_position, 0.0)
	officer.rig.play_action(&"point")
	if suspect.is_in_vehicle() and suspect.vehicle.speed_kmh() > 8.0 or suspect.is_down():
		return
	_hold += THINK_SECONDS
	if _hold >= GRAB_SECONDS:
		_hold = 0.0
		Police.arrest()


func _climb_in(officer: Npc) -> void:
	if car.crew == null:
		car.crew = AmbientDriver.new()
		car.crew.profile = officer.profile
	officers.erase(officer)
	Game.population.dismiss(officer)


## The hunt is over: officers return to the car and drive off.
func _stand_down() -> void:
	if is_cruising:
		return
	var team := officers.duplicate()
	for i in team.size():
		_command(team[i], position(), i, true)
	if officers.is_empty() and not is_lost():
		cruise(position())
