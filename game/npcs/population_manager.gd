class_name PopulationManager
extends Node3D
## People on the streets around the player: how many depends on the
## neighbourhood, the hour, the weather and the settings.

const CAP: Array[int] = [10, 18, 28, 40]
const NEAREST: float = 48.0
const FARTHEST: float = 105.0
const KEEP: float = 135.0
const SPAWN_SECONDS: float = 0.22
## Distances of the rig detail levels.
const DETAIL: Array[float] = [16.0, 38.0]
const REST_SECONDS: float = 40.0
## Region style -> roles that show up there, repeated for more weight.
const ROLES: Dictionary = {
	&"financial": [&"business", &"business", &"civilian"],
	&"port": [&"worker", &"worker", &"civilian"],
	&"industrial": [&"worker", &"worker", &"civilian"],
	&"beachfront": [&"beach", &"beach", &"civilian"],
	&"beach": [&"beach"],
	&"luxury": [&"business", &"civilian"],
	&"commercial": [&"civilian", &"civilian", &"business"],
	&"farmland": [&"rural"],
	&"village": [&"rural", &"civilian"],
}

var people: Array[Npc] = []
var special: Array[Npc] = []

var _wait: float = 0.0
var _check: int = 0
var _filled: bool = false
var _dice: RandomNumberGenerator = RandomNumberGenerator.new()
var _down_since: Dictionary = {}


func _ready() -> void:
	Game.population = self
	_dice.randomize()
	Events.danger_raised.connect(_on_danger)


func _process(delta: float) -> void:
	if Game.player == null or not Game.player.is_inside_tree():
		return
	var center: Vector3 = Game.player.global_position
	if not _filled:
		_filled = true
		for i in _target(center):
			_spawn_somewhere(center, 9.0)
	_measure(center)
	_wait -= delta
	if _wait <= 0.0:
		_wait = SPAWN_SECONDS
		_recycle()
		if people.size() < _target(center):
			_spawn_somewhere(center, NEAREST)


## Spawns a person that the pool will not recycle (missions, shops, police).
func spawn_persistent(profile: CharacterProfile, position: Vector3, yaw: float = 0.0) -> Npc:
	var npc := Npc.create(profile)
	npc.behaviour = &"idle"
	npc._wait = INF
	add_child(npc)
	npc.global_position = position
	npc.rotation.y = yaw
	special.append(npc)
	return npc


## Gives a person spawned with spawn_persistent back to the crowd.
func adopt(npc: Npc) -> void:
	special.erase(npc)
	if npc not in people:
		people.append(npc)
	npc.set_scripted(false)


## Takes a special person off the street.
func dismiss(npc: Npc) -> void:
	special.erase(npc)
	npc.queue_free()


## Removes ambient people near a point (mission staging).
func clear_area(center: Vector3, radius: float) -> void:
	for npc: Npc in people.duplicate():
		if is_instance_valid(npc) and npc.global_position.distance_to(center) < radius:
			_remove(npc)


func _target(center: Vector3) -> int:
	var region := MapLayout.region_at(center.x, center.z)
	var share: float = float(region["ped"]) * MapLayout.activity_at(region["style"], Clock.hour())
	if Weather.wetness > 0.5:
		share *= 0.45
	var setting := clampf(float(Settings.value(&"population_density")), 0.0, 1.5)
	return roundi(CAP[clampi(int(Settings.value(&"quality")), 0, 3)] * share * setting)


## Keeps distance and detail of a few people per frame up to date.
func _measure(center: Vector3) -> void:
	var camera := get_viewport().get_camera_3d()
	var eye := camera.global_position if camera != null else center
	# Missions and the police free their people without asking.
	people = people.filter(is_instance_valid)
	special = special.filter(is_instance_valid)
	var all: Array[Npc] = []
	all.append_array(people)
	all.append_array(special)
	for i in mini(all.size(), 12):
		_check = (_check + 1) % all.size()
		var npc := all[_check]
		npc.distance = npc.global_position.distance_to(center)
		var seen := npc.global_position.distance_to(eye)
		npc.rig.set_detail(0 if seen < DETAIL[0] else (1 if seen < DETAIL[1] else 2))


func _recycle() -> void:
	var now := Time.get_ticks_msec() * 0.001
	for npc: Npc in people.duplicate():
		if not is_instance_valid(npc):
			people.erase(npc)
		elif npc.distance > KEEP:
			_remove(npc)
		elif npc.health <= 0.0:
			var since: float = _down_since.get_or_add(npc.get_instance_id(), now)
			if now - since > REST_SECONDS and not _is_seen(npc.global_position):
				_remove(npc)


func _remove(npc: Npc) -> void:
	people.erase(npc)
	_down_since.erase(npc.get_instance_id())
	npc.queue_free()


func _spawn_somewhere(center: Vector3, nearest: float) -> void:
	for attempt in 6:
		var radius := sqrt(_dice.randf_range(nearest * nearest, FARTHEST * FARTHEST))
		var guess := center + Vector3.RIGHT.rotated(Vector3.UP, _dice.randf() * TAU) * radius
		var walk := SidewalkWalk.new(_dice)
		if not walk.start_near(guess):
			continue
		var at := walk.point()
		var gap := at.distance_to(center)
		if gap < nearest or gap > KEEP - 10.0:
			continue
		if gap < 75.0 and nearest > 20.0 and _is_seen(at):
			continue
		if Game.world != null and not Game.world.is_ready_at(at):
			continue
		if _dice.randf() < 0.16:
			_spawn_chat(walk)
		else:
			_spawn_one(at, walk.edge.direction(walk.along)).start_walk(walk)
		return


func _spawn_one(at: Vector3, way: Vector3) -> Npc:
	var region := MapLayout.region_at(at.x, at.z)
	var roles: Array = ROLES.get(region["style"], [&"civilian"])
	var role: StringName = roles[_dice.randi() % roles.size()]
	var profile := CharacterFactory.random_profile(_dice, role, region.get("wealth", 0.5))
	var npc := Npc.create(profile)
	add_child(npc)
	npc.global_position = at + Vector3.UP * 0.12
	npc.rotation.y = atan2(-way.x, -way.z)
	npc.distance = 60.0
	people.append(npc)
	return npc


## Two people who stopped for a word.
func _spawn_chat(walk: SidewalkWalk) -> void:
	var way := walk.edge.direction(walk.along)
	var at := walk.point()
	var seconds := _dice.randf_range(25.0, 70.0)
	_spawn_one(at - way * 0.55, way).linger(&"talk", seconds)
	_spawn_one(at + way * 0.55, -way).linger(&"listen", seconds + 0.5)


func _is_seen(at: Vector3) -> bool:
	var camera := get_viewport().get_camera_3d()
	return camera != null and camera.is_position_in_frustum(at + Vector3.UP)


func _on_danger(at: Vector3, radius: float, intensity: float) -> void:
	for npc in people:
		if is_instance_valid(npc) and npc.global_position.distance_to(at) < radius:
			npc.frighten(at, intensity)
