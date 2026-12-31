class_name MissionStage
extends Node3D
## Everything one mission (or event, or police operation) has in the world.
## Actors are kept by id, shown near the player and rebuilt from plain data
## after a retry or a load.

signal actor_downed(actor: MissionActor)

const PRESENCE_SECONDS: float = 0.12

var actors: Dictionary = {}
## True while the screen is dark and the player is being moved.
var busy: bool = false
## Fades the screen for relocate(); set by Missions.
var overlay: MissionOverlay = null

var _presence: float = 0.0
var _queue: Array[MissionActor] = []


## Adds an actor described by mission data; the key decides what it is.
func add(info: Dictionary) -> MissionActor:
	var id: StringName = info.get("id", StringName("actor_%d" % actors.size()))
	if actors.has(id):
		return actors[id]
	var actor: MissionActor
	if info.has("car"):
		actor = MissionVehicle.new()
	elif info.has("prop"):
		actor = MissionProp.new()
	else:
		actor = MissionPerson.new()
	actor.setup(id, info, self)
	actors[id] = actor
	return actor


func add_all(list: Array) -> void:
	for info: Dictionary in list:
		if StoryState.check(info.get("if", "")):
			add(info)


func find(id: StringName) -> MissionActor:
	return actors.get(id)


func person(id: StringName) -> MissionPerson:
	return actors.get(id) as MissionPerson


func vehicle(id: StringName) -> MissionVehicle:
	return actors.get(id) as MissionVehicle


func remove(id: StringName) -> void:
	if actors.has(id):
		(actors[id] as MissionActor).hide_node()
		actors.erase(id)


## Moves an actor from another stage without rebuilding its body.
func adopt(actor: MissionActor) -> void:
	if actors.has(actor.id):
		return
	actor.stage.actors.erase(actor.id)
	actor.stage = self
	actor.clear_prompt()
	actors[actor.id] = actor


func clear() -> void:
	for actor: MissionActor in actors.values():
		actor.hide_node()
	actors.clear()
	_queue.clear()


## Lets people walk off and leaves vehicles parked instead of vanishing.
func dissolve(delay_people: float = 25.0) -> void:
	for actor: MissionActor in actors.values():
		if not actor.is_live():
			continue
		if actor is MissionVehicle and MissionHero.rides(actor as MissionVehicle):
			continue
		if actor is MissionProp:
			actor.hide_node()
		else:
			_free_later(actor.node, delay_people)
	actors.clear()


func tick(delta: float) -> void:
	for actor: MissionActor in actors.values():
		actor.tick(delta)
	_presence -= delta
	if _presence <= 0.0 and MissionHero.is_real():
		_presence = PRESENCE_SECONDS
		_update_presence()


# --- moving the player -----------------------------------------------------------


## Long jump: dark screen, load the ground, place, light. Runs at once when
## there is no world (tests).
func relocate(destination: Vector3, yaw: float) -> void:
	if not MissionHero.is_real() or Game.world == null:
		MissionHero.put(destination, yaw)
		return
	busy = true
	var player := Game.player
	player.set_control_enabled(false)
	if overlay != null:
		await overlay.fade_out(0.35)
	if is_instance_valid(player) and is_instance_valid(Game.world):
		await Game.world.prepare_area(destination)
	if is_instance_valid(player) and MissionHero.is_real():
		MissionHero.put(destination, yaw)
		if not MissionHero.is_driving():
			player.snap_to_ground()
		player.set_control_enabled(true)
	busy = false
	if overlay != null:
		overlay.fade_in(0.5)


# --- save and retry ----------------------------------------------------------------


func snapshot() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for actor: MissionActor in actors.values():
		result.append(actor.to_save())
	return result


func restore(saved: Array) -> void:
	clear()
	for entry: Dictionary in saved:
		var info: Dictionary = entry["data"].duplicate(true)
		info["id"] = entry["id"]
		info["pos"] = entry["pos"]
		info["yaw"] = entry["yaw"]
		add(info)
	# Second pass: riders need their vehicles to exist.
	for entry: Dictionary in saved:
		(actors[entry["id"]] as MissionActor).from_save(entry)


# --- internals -----------------------------------------------------------------------


## Spreads node creation: at most one spawn per presence tick.
func _update_presence() -> void:
	if _queue.is_empty():
		_queue.assign(actors.values())
	var focus := MissionHero.position()
	while not _queue.is_empty():
		var actor: MissionActor = _queue.pop_back()
		if actors.get(actor.id) == actor and actor.update_presence(focus):
			return


func _free_later(target: Node3D, seconds: float) -> void:
	if target is Npc:
		(target as Npc).set_scripted(false)
	var timer := get_tree().create_timer(seconds, false)
	timer.timeout.connect(
		func() -> void:
			if is_instance_valid(target) and target != MissionHero.vehicle_node():
				target.queue_free()
	)
