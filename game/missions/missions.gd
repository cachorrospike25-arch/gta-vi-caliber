extends Node
## Campaign, side stories, jobs, races, events and conversations (autoload
## `Missions`). The public face of the module: interfaces call and listen
## here, the work is done by the classes in missions/core and friends.

## speaker is a display name; choices holds texts, answer with choose().
signal dialogue_line(speaker: String, text: String, choices: Array)
signal dialogue_closed
signal letterbox_changed(active: bool)
signal phone_message_received(message: Dictionary)
signal log_changed

const RESPAWN_WAIT: float = 9.0
const PROMPT_MODE: StringName = &"prompt"

var active: StringName = &""
var completed: Array[StringName] = []
## Story objects Ravi carries: id -> quantity (see KeyItems).
var key_items: Dictionary = {}
## Region without electricity right now, or &"".
var blackout_region: StringName = &""

var run: MissionRun = null
## Tests and dev tools switch the story's own beginning off.
var auto_start: bool = true
var journal: MissionJournal = MissionJournal.new()
var phone: MissionPhone = MissionPhone.new()
var newspaper: Newspaper = Newspaper.new()
var markers: MissionMarkers
var dialogue: DialoguePlayer
var overlay: MissionOverlay
var lobby: MissionLobby

var _live: bool = false
var _saved_run: Dictionary = {}
var _asking_retry: bool = false
var _retry_wait: float = -1.0
var _auto_wait: float = -1.0
var _by_press: bool = false


func _ready() -> void:
	markers = MissionMarkers.new()
	dialogue = DialoguePlayer.new()
	overlay = MissionOverlay.new()
	lobby = MissionLobby.new()
	for node: Node in [markers, dialogue, lobby, overlay]:
		add_child(node)
	overlay.visible = false
	dialogue.line_shown.connect(_on_line_shown)
	dialogue.ended.connect(_on_dialogue_ended)
	dialogue.flags_chosen.connect(_on_flags_chosen)
	overlay.dialogue.choice_made.connect(choose)
	overlay.dialogue.advance_pressed.connect(advance)
	overlay.dialogue.skip_pressed.connect(func() -> void: dialogue.skip())
	phone.received.connect(func(item: Dictionary) -> void: phone_message_received.emit(item))
	Events.day_changed.connect(func(_day: int) -> void: newspaper.update())
	SaveSystem.register("missions", self)


func _process(delta: float) -> void:
	if not _live:
		return
	if not is_instance_valid(Game.player) or Game.state == Game.State.MENU:
		_end_session()
	elif Game.state != Game.State.LOADING:
		tick(delta)


## One step of everything. Public so tests can run the module without frames.
func tick(delta: float) -> void:
	dialogue.tick(delta)
	markers.tick(delta)
	if run != null:
		run.tick(delta)
		if run != null:
			_tick_failure(delta)
	else:
		lobby.tick(delta)
		_tick_auto_start(delta)
	phone.tick(delta, run != null, dialogue.active)


# --- queries ---------------------------------------------------------------------


func is_completed(id: StringName) -> bool:
	return id in completed


func objective_text() -> String:
	return run.objective if run != null else ""


## Can this mission begin right now (story, hour, not already done)?
func can_start(id: StringName) -> bool:
	var mission := MissionDb.get_mission(id)
	if mission.is_empty() or run != null:
		return false
	if is_completed(id) and not mission.get("repeat", false):
		return false
	return StoryState.check(mission.get("requires", "")) and _in_hours(mission)


## Missions the player can go to, for map, phone and journal.
func available() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for mission in MissionDb.all():
		var id: StringName = mission["id"]
		var start: Dictionary = mission.get("start", {})
		if is_completed(id) and not mission.get("repeat", false) or start.has("auto"):
			continue
		if id == active or not StoryState.check(mission.get("requires", "")):
			continue
		var place := MissionPlace.resolve(start["at"])
		(
			result
			. append(
				{
					"id": id,
					"title": mission["title"],
					"kind": mission["kind"],
					"giver": start.get("who", &""),
					"giver_name": Cast.display_name(start["who"]) if start.has("who") else "",
					"summary": mission.get("summary", ""),
					"position": place.position,
					"region": MapLayout.region_at(place.position.x, place.position.z)["name"],
					"reward": mission.get("reward", {}).get("cash", 0),
					"hours": mission.get("hours", []),
					"open_now": _in_hours(mission),
				}
			)
		)
	return result


func log_entries() -> Array[Dictionary]:
	return journal.entries(active)


## Newest first: {"title", "body", "section", "day"}
func headlines() -> Array[Dictionary]:
	return newspaper.pages


# --- playing -----------------------------------------------------------------------


func start(id: StringName) -> bool:
	if not can_start(id):
		return false
	_by_press = true
	_launch(MissionDb.get_mission(id))
	return true


## Plays a finished mission again. Choices made in a replay do not change
## the story; money and flags are not given twice.
func replay(id: StringName) -> bool:
	var mission := MissionDb.get_mission(id)
	if run != null or mission.is_empty() or not is_completed(id):
		return false
	if not MissionJournal.can_replay(mission):
		return false
	_by_press = false
	_launch(mission)
	return true


## Back to the last checkpoint after a failure (or on request).
func retry() -> void:
	if run == null:
		return
	_asking_retry = false
	_retry_wait = -1.0
	if run.state == MissionRun.State.RUNNING:
		run.state = MissionRun.State.FAILED
	await run.retry()


func abandon() -> void:
	if run == null:
		return
	_asking_retry = false
	_retry_wait = -1.0
	run.abort()
	_close_run()


## Answers the question of the current dialogue line.
func choose(index: int) -> void:
	if _asking_retry:
		if index < 0 or index > 1:
			return
		_asking_retry = false
		dialogue.stop()
		if index == 0:
			retry()
		else:
			abandon()
		return
	dialogue.choose(index)


## Next dialogue line, please.
func advance() -> void:
	dialogue.advance()


# --- key items ------------------------------------------------------------------------


func give_key_item(id: StringName) -> void:
	key_items[id] = int(key_items.get(id, 0)) + 1
	Events.notify.emit("Você guardou: %s" % KeyItems.name_of(id), &"info")


func take_key_item(id: StringName) -> void:
	key_items[id] = int(key_items.get(id, 0)) - 1
	if key_items[id] <= 0:
		key_items.erase(id)


# --- session --------------------------------------------------------------------------------


## Called by Main once player and world exist.
func begin_session(is_new_game: bool) -> void:
	_live = true
	overlay.visible = true
	StoryState.draft.clear()
	lobby.open()
	if not is_new_game and not _saved_run.is_empty():
		_resume()
	else:
		_auto_wait = 1.0


func reset_state() -> void:
	_drop_run()
	active = &""
	completed.clear()
	key_items.clear()
	blackout_region = &""
	_saved_run = {}
	journal.reset()
	phone.reset()
	newspaper.reset()
	Reputation.reset()
	StoryState.draft.clear()


func save_data() -> Dictionary:
	return {
		"completed": completed,
		"key_items": key_items,
		"journal": journal.to_save(),
		"phone": phone.to_save(),
		"newspaper": newspaper.to_save(),
		"reputation": Reputation.to_save(),
		"run": run.to_save() if run != null and MissionDb.all().has(run.mission) else {},
	}


func load_data(data: Dictionary) -> void:
	_drop_run()
	completed.assign(data.get("completed", []))
	key_items = data.get("key_items", {})
	journal.from_save(data.get("journal", {}))
	phone.from_save(data.get("phone", {}))
	newspaper.from_save(data.get("newspaper", {}))
	Reputation.from_save(data.get("reputation", {}))
	_saved_run = data.get("run", {})
	active = _saved_run.get("id", &"")


# --- internals -------------------------------------------------------------------------------


func _in_hours(mission: Dictionary) -> bool:
	if not mission.has("hours"):
		return true
	var from: float = mission["hours"][0]
	var to: float = mission["hours"][1]
	var now := Clock.hour()
	return now >= from and now < to if from <= to else now >= from or now < to


func _launch(mission: Dictionary) -> void:
	_prepare_run(mission)
	lobby.hand_over(mission["id"], run.stage)
	lobby.close()
	overlay.show_title(mission["title"], MissionDb.subtitle(mission))
	Sound.set_music(&"mission")
	Events.mission_started.emit(active)
	run.begin()
	log_changed.emit()


func _prepare_run(mission: Dictionary) -> void:
	var stage := MissionStage.new()
	stage.name = "Stage"
	stage.overlay = overlay
	add_child(stage)
	run = MissionRun.new(mission, stage, dialogue, markers, overlay)
	run.started_by_press = _by_press
	run.failed.connect(_on_run_failed)
	run.completed.connect(_on_run_completed)
	active = mission["id"]


func _resume() -> void:
	var saved := _saved_run
	_saved_run = {}
	var mission := MissionDb.get_mission(saved.get("id", &""))
	if mission.is_empty():
		active = &""
		return
	lobby.close()
	_by_press = false
	_prepare_run(mission)
	Events.mission_started.emit(active)
	Sound.set_music(&"mission")
	run.resume(saved)


func _on_run_completed() -> void:
	var mission := run.mission
	var id: StringName = mission["id"]
	var is_first_time := id not in completed
	if is_first_time or mission.get("repeat", false):
		StoryState.commit()
		MissionRewards.pay(mission.get("reward", {}), run.counters)
	if is_first_time and not mission.get("generated", false):
		completed.append(id)
	journal.note_completed(id, run.seconds)
	Game.add_stat(&"missions_completed")
	overlay.show_title(mission.get("closing", "Concluída"), mission["title"])
	Sound.play(&"mission_complete")
	Events.mission_completed.emit(id)
	run.stage.dissolve()
	_close_run()
	newspaper.update()
	if SaveSystem.autosave_enabled:
		SaveSystem.save()


func _close_run() -> void:
	_drop_run()
	active = &""
	StoryState.draft.clear()
	Police.enabled = true
	Sound.set_music(&"explore")
	lobby.open()
	_auto_wait = 5.0
	log_changed.emit()


func _drop_run() -> void:
	_asking_retry = false
	_retry_wait = -1.0
	dialogue.stop()
	if run != null:
		run.stage.clear()
		run.stage.queue_free()
		run = null


func _on_run_failed(reason: String) -> void:
	Events.mission_failed.emit(active, reason)
	Game.add_stat(&"missions_failed")
	Sound.play(&"mission_failed")
	_retry_wait = 1.6


## After a failure: waits until the player is on their feet, then asks.
func _tick_failure(delta: float) -> void:
	if _retry_wait < 0.0 or run.state != MissionRun.State.FAILED:
		return
	_retry_wait -= delta
	if MissionHero.is_down() and _retry_wait > -RESPAWN_WAIT:
		_retry_wait = maxf(_retry_wait, 0.05)
		return
	if _retry_wait <= 0.0:
		_retry_wait = -1.0
		_asking_retry = true
		dialogue.play(_retry_question(run.fail_reason), PROMPT_MODE, null)


func _retry_question(reason: String) -> Array:
	var question := {
		"kind": "line",
		"if": "",
		"speaker": &"narrador",
		"mood": &"neutral",
		"text": reason,
		"choices":
		[
			{"if": "", "text": "Tentar de novo", "set": {}, "to": DialogueScript.END},
			{"if": "", "text": "Deixar para depois", "set": {}, "to": DialogueScript.END},
		],
	}
	return [question]


func _tick_auto_start(delta: float) -> void:
	if _auto_wait < 0.0 or not auto_start:
		return
	_auto_wait -= delta
	if _auto_wait >= 0.0:
		return
	for mission in MissionDb.all():
		if mission.get("start", {}).has("auto") and can_start(mission["id"]):
			_by_press = false
			_launch(mission)
			return


func _end_session() -> void:
	_live = false
	_drop_run()
	active = &""
	markers.clear()
	lobby.close()
	overlay.visible = false
	overlay.set_letterbox(false)


# --- conversation plumbing ---------------------------------------------------------------------


func _on_line_shown(entry: Dictionary, choices: Array) -> void:
	var texts: Array = choices.map(func(choice: Dictionary) -> String: return choice["text"])
	var speaker := Cast.display_name(entry["speaker"])
	var seconds := DialogueScript.reading_time(entry["text"])
	dialogue_line.emit(speaker, entry["text"], texts)
	if not dialogue_line.get_connections().is_empty():
		Events.subtitle.emit(speaker, entry["text"], seconds)
	else:
		overlay.dialogue.show_line(entry["speaker"], entry["text"], PackedStringArray(texts))
	if dialogue.mode == &"scene":
		overlay.set_letterbox(true)
		letterbox_changed.emit(true)


func _on_dialogue_ended() -> void:
	overlay.dialogue.hide()
	overlay.set_letterbox(false)
	letterbox_changed.emit(false)
	dialogue_closed.emit()


func _on_flags_chosen(flags: Dictionary) -> void:
	for key: StringName in flags:
		StoryState.draft[key] = flags[key]
	if run == null:
		StoryState.commit()
