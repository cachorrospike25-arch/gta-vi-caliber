class_name MissionRun
extends RefCounted
## One attempt at one mission: walks through its steps, keeps the checkpoint,
## notices failure. Knows nothing about menus or saves; Missions does.

signal failed(reason: String)
signal completed

enum State { RUNNING, FAILED, COMPLETED, ABORTED }

const MAX_STEPS_PER_TICK: int = 24

var mission: Dictionary = {}
var stage: MissionStage = null
var dialogue: DialoguePlayer = null
var markers: MissionMarkers = null
var overlay: MissionOverlay = null
var step: MissionStep = null
var index: int = -1
var state: State = State.RUNNING
var fail_reason: String = ""
var seconds: float = 0.0
var retries: int = 0
## Free numbers for steps and hooks (best lap, crates saved...).
var counters: Dictionary = {}
var checkpoint: Dictionary = {}
var objective: String = ""
## The player already talked to the giver: the first scene plays at once.
var started_by_press: bool = false

var _hero_was_down: bool = false


func _init(
	data: Dictionary,
	new_stage: MissionStage,
	new_dialogue: DialoguePlayer,
	new_markers: MissionMarkers,
	new_overlay: MissionOverlay
) -> void:
	mission = data
	stage = new_stage
	dialogue = new_dialogue
	markers = new_markers
	overlay = new_overlay
	stage.actor_downed.connect(_on_actor_downed)


func id() -> StringName:
	return mission["id"]


func begin() -> void:
	StoryState.draft.clear()
	stage.add_all(mission.get("actors", []))
	Police.enabled = mission.get("police", true)
	_store_checkpoint(0)
	_enter(0)


func tick(delta: float) -> void:
	if state != State.RUNNING or stage.busy:
		return
	seconds += delta
	stage.tick(delta)
	_check_hero()
	for _i in MAX_STEPS_PER_TICK:
		if state != State.RUNNING or step == null:
			return
		step.tick(delta)
		if step.status == MissionStep.Status.RUNNING:
			return
		if step.status == MissionStep.Status.FAILED:
			fail(step.reason)
			return
		var finished := step
		finished.finish()
		_enter(index + 1)


func fail(why: String) -> void:
	if state != State.RUNNING:
		return
	state = State.FAILED
	fail_reason = why
	dialogue.stop()
	if step != null:
		step.finish()
		step = null
	meter("", -1.0)
	failed.emit(why)


## Back to the last checkpoint: world, flags and player as they were.
func retry() -> void:
	retries += 1
	await _restore()


func abort() -> void:
	if state == State.COMPLETED:
		return
	state = State.ABORTED
	dialogue.stop()
	if step != null:
		step.finish()
		step = null
	meter("", -1.0)
	StoryState.draft.clear()
	stage.clear()


# --- services for steps ------------------------------------------------------------


func announce(text: String) -> void:
	objective = text
	Events.mission_objective_changed.emit(id(), text)


## Plays a scene by short name ("chegada") or full id ("m01.chegada").
func speak(scene: String, mode: StringName) -> void:
	var full := scene if scene.contains(".") else "%s.%s" % [id(), scene]
	dialogue.play(MissionDb.scene(StringName(full)), mode, stage)


func meter(label: String, ratio: float) -> void:
	if overlay != null:
		overlay.set_meter(label, ratio)


## Big word in the middle of the screen (countdowns).
func flash(text: String) -> void:
	if overlay != null:
		overlay.flash_text(text)


func color() -> Color:
	match mission.get("kind", &"side"):
		&"main":
			return MissionMarkers.MAIN
		&"race":
			return MissionMarkers.RACE
		&"job":
			return MissionMarkers.JOB
	return MissionMarkers.SIDE


# --- save --------------------------------------------------------------------------


func to_save() -> Dictionary:
	return {"id": id(), "checkpoint": checkpoint.duplicate(true), "retries": retries}


func resume(saved: Dictionary) -> void:
	checkpoint = saved["checkpoint"]
	retries = saved.get("retries", 0)
	await _restore()


# --- internals -----------------------------------------------------------------------


func _enter(new_index: int) -> void:
	var steps: Array = mission["steps"]
	index = new_index
	while index < steps.size() and not StoryState.check(steps[index].get("if", "")):
		index += 1
	if index >= steps.size():
		step = null
		state = State.COMPLETED
		meter("", -1.0)
		completed.emit()
		return
	if steps[index].get("checkpoint", false):
		_store_checkpoint(index)
	step = MissionSteps.create(steps[index]["type"])
	step.begin(self, steps[index])


func _store_checkpoint(at_index: int) -> void:
	checkpoint = {
		"index": at_index,
		"actors": stage.snapshot(),
		"draft": StoryState.draft.duplicate(),
		"counters": counters.duplicate(),
		"key_items": Missions.key_items.duplicate(),
		"hero": MissionHero.position(),
		"yaw": atan2(-MissionHero.facing().x, -MissionHero.facing().z),
		"ride": _hero_ride(),
	}


## What the player drives: a mission vehicle by id, or their own by model.
func _hero_ride() -> Dictionary:
	for actor: MissionActor in stage.actors.values():
		if actor is MissionVehicle and MissionHero.rides(actor as MissionVehicle):
			return {"id": actor.id}
	var car := MissionHero.vehicle_node()
	if car != null and car.spec != null:
		return {"spec": car.spec.id}
	return {}


func _restore() -> void:
	var steps: Array = mission["steps"]
	state = State.RUNNING
	StoryState.draft = (checkpoint["draft"] as Dictionary).duplicate()
	counters = (checkpoint["counters"] as Dictionary).duplicate()
	Missions.key_items = (checkpoint["key_items"] as Dictionary).duplicate()
	Police.clear()
	Police.enabled = mission.get("police", true)
	MissionHero.step_out()
	stage.restore(checkpoint["actors"])
	var target: Vector3 = checkpoint["hero"]
	var yaw: float = checkpoint["yaw"]
	var first: Dictionary = steps[mini(int(checkpoint["index"]), steps.size() - 1)]
	if first.has("respawn"):
		var place := MissionPlace.resolve(first["respawn"])
		target = place.position
		yaw = place.yaw
	if MissionHero.is_real() and flat_far(target):
		await stage.relocate(target, yaw)
	else:
		MissionHero.put(target, yaw)
	if state != State.RUNNING:
		return
	if MissionHero.is_real():
		Game.player.heal(Game.player.max_health)
	_board_checkpoint_ride(checkpoint["ride"], target, yaw)
	_enter(int(checkpoint["index"]))


static func flat_far(target: Vector3) -> bool:
	return MissionStep.flat_gap(MissionHero.position(), target) > 2.0


func _board_checkpoint_ride(ride: Dictionary, target: Vector3, yaw: float) -> void:
	var car: MissionVehicle = null
	if ride.has("id"):
		car = stage.vehicle(ride["id"])
	elif ride.has("spec"):
		car = stage.add({"id": &"hero_ride", "car": ride["spec"], "pos": target, "yaw": yaw})
	if car == null:
		return
	if MissionHero.is_real() and not car.is_live():
		car.show_node()
	if car.is_live() or not MissionHero.is_real():
		MissionHero.board(car)


func _check_hero() -> void:
	var is_down := MissionHero.is_down()
	if is_down and not _hero_was_down:
		fail("Ravi não aguentou.")
	_hero_was_down = is_down


func _on_actor_downed(actor: MissionActor) -> void:
	if state != State.RUNNING or not actor.data.get("vital", false):
		return
	if actor is MissionVehicle:
		fail(actor.data.get("lost", "O veículo ficou destruído."))
	else:
		fail(actor.data.get("lost", "%s foi ferido." % (actor as MissionPerson).display_name()))
