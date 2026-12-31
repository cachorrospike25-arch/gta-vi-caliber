class_name DialoguePlayer
extends Node
## Runs one conversation at a time: timing, choices, bodies and camera.
## Interfaces only show what it announces and call choose()/advance().
##
## Modes: &"scene" (player stops, camera frames the talk), &"phone" and
## &"radio" (player keeps control, lines run by themselves).

signal line_shown(entry: Dictionary, choices: Array)
signal flags_chosen(flags: Dictionary)
signal ended

const MIN_SECONDS: float = 0.3
## A question asked while driving waits this long, then takes the first option.
const DRIVING_CHOICE_SECONDS: float = 25.0

var active: bool = false
var mode: StringName = &"scene"
var entry: Dictionary = {}
var choices: Array = []

var _entries: Array = []
var _index: int = -1
var _left: float = 0.0
var _shown_for: float = 0.0
var _stage: MissionStage = null
var _camera: Camera3D = null
var _camera_before: Camera3D = null
var _line_number: int = 0
var _last_speaker: StringName = &""
var _partner: StringName = &""
var _side: float = 1.0
var _holds_player: bool = false


func play(entries: Array, new_mode: StringName, stage: MissionStage) -> void:
	if active:
		_finish()
	_entries = entries
	_stage = stage
	mode = new_mode
	active = true
	_index = -1
	_line_number = 0
	_last_speaker = &""
	_partner = _first_partner()
	if mode == &"scene" and MissionHero.is_real():
		if MissionHero.is_driving():
			mode = &"radio"
		else:
			_open_scene()
	_next()


func tick(delta: float) -> void:
	if not active:
		return
	_shown_for += delta
	_left -= delta
	if _left > 0.0:
		return
	if choices.is_empty():
		_next()
	elif mode != &"scene" and _shown_for > DRIVING_CHOICE_SECONDS:
		choose(0)


## Next line now. Ignored for a moment after a line appears and while a
## question waits for an answer.
func advance() -> void:
	if active and choices.is_empty() and _shown_for >= MIN_SECONDS:
		_next()


## Runs through the rest of the scene; stops at a question.
func skip() -> void:
	while active and choices.is_empty():
		_next()


func choose(index: int) -> void:
	if not active or index < 0 or index >= choices.size():
		return
	var choice: Dictionary = choices[index]
	choices = []
	if not choice["set"].is_empty():
		flags_chosen.emit(choice["set"])
	if choice["to"] != &"":
		_jump(choice["to"])
	if active:
		_next()


func stop() -> void:
	if active:
		_finish()


# --- flow ------------------------------------------------------------------------


func _next() -> void:
	while active:
		_index += 1
		if _index >= _entries.size():
			_finish()
			return
		var item: Dictionary = _entries[_index]
		match item["kind"]:
			"jump":
				_jump(item["to"])
			"stage":
				if _direct(item["words"]):
					return
			"line":
				if StoryState.check(item["if"]):
					_show(item)
					return


func _jump(label: StringName) -> void:
	if label == DialogueScript.END:
		_finish()
		return
	for i in _entries.size():
		if _entries[i]["kind"] == "label" and _entries[i]["name"] == label:
			_index = i
			return
	push_error("dialogue: no label %s" % label)
	_finish()


func _show(item: Dictionary) -> void:
	entry = item
	choices = (item["choices"] as Array).filter(
		func(choice: Dictionary) -> bool: return StoryState.check(choice["if"])
	)
	_shown_for = 0.0
	_left = DialogueScript.reading_time(item["text"])
	_play_bodies(item)
	if mode == &"scene" and _camera != null:
		var same: bool = item["speaker"] == _last_speaker
		_cut(DialogueShots.pick(_line_number, item["mood"], not choices.is_empty(), same))
	_last_speaker = item["speaker"]
	_line_number += 1
	line_shown.emit(item, choices)


func _finish() -> void:
	active = false
	entry = {}
	choices = []
	_quiet_bodies()
	_close_scene()
	ended.emit()


## Stage directions. Returns true when the scene has to wait.
func _direct(words: PackedStringArray) -> bool:
	match words[0]:
		"act":
			var npc := _npc(StringName(words[1]))
			var rig := NpcBridge.hero_rig() if words[1] == "ravi" else (npc.rig if npc else null)
			if rig != null:
				rig.play_action(StringName(words[2]))
		"shot":
			_cut(StringName(words[1]))
		"sound":
			Sound.play(StringName(words[1]))
		"wait":
			_left = words[1].to_float()
			_shown_for = 0.0
			return true
	return false


# --- bodies ------------------------------------------------------------------------


func _first_partner() -> StringName:
	for item: Dictionary in _entries:
		if item["kind"] == "line" and item["speaker"] != &"ravi":
			if _stage != null and _stage.person(item["speaker"]) != null:
				return item["speaker"]
	return &""


func _npc(id: StringName) -> Npc:
	if _stage == null:
		return null
	var person := _stage.person(id)
	return person.npc() if person != null and person.is_live() else null


func _play_bodies(item: Dictionary) -> void:
	_quiet_bodies()
	if item["speaker"] == &"ravi":
		var rig := NpcBridge.hero_rig()
		if rig != null:
			rig.set_talking(true)
			rig.set_expression(item["mood"])
		return
	var npc := _npc(item["speaker"])
	if npc != null:
		NpcBridge.speak(npc, true, item["mood"])
		if _line_number % 2 == 0:
			NpcBridge.act(npc, &"talk")


func _quiet_bodies() -> void:
	if _last_speaker == &"ravi":
		var rig := NpcBridge.hero_rig()
		if rig != null:
			rig.set_talking(false)
	elif _last_speaker != &"":
		NpcBridge.speak(_npc(_last_speaker), false, &"neutral")


# --- camera --------------------------------------------------------------------------


func _open_scene() -> void:
	_holds_player = true
	Game.player.set_control_enabled(false)
	Game.state = Game.State.CUTSCENE
	var npc := _npc(_partner)
	if npc == null:
		return
	_face_each_other(npc)
	_camera_before = get_viewport().get_camera_3d()
	_camera = Camera3D.new()
	_camera.near = 0.08
	_camera.far = 5000.0
	add_child(_camera)
	_side = _open_side(npc)
	_camera.make_current()


func _close_scene() -> void:
	if _camera != null:
		if is_instance_valid(_camera_before) and _camera_before.is_inside_tree():
			_camera_before.make_current()
		_camera.queue_free()
		_camera = null
	if _holds_player:
		_holds_player = false
		if is_instance_valid(Game.player):
			Game.player.set_control_enabled(true)
		if Game.state == Game.State.CUTSCENE:
			Game.state = Game.State.PLAYING


## Two people talk at arm's length and look at each other.
func _face_each_other(npc: Npc) -> void:
	var hero := Game.player.global_position
	var gap := hero - npc.global_position
	var flat := Vector3(gap.x, 0.0, gap.z)
	if flat.length() < 1.3 or flat.length() > 3.2:
		var direction := flat.normalized() if flat.length() > 0.1 else -npc.global_basis.z
		hero = npc.global_position + direction * 1.9
		hero.y = maxf(npc.global_position.y, hero.y - 0.5)
	npc.rotation.y = MissionPlace.yaw_toward(npc.global_position, hero)
	Game.player.teleport(hero, MissionPlace.yaw_toward(hero, npc.global_position))


## Side of the conversation with more free space for the camera.
func _open_side(npc: Npc) -> float:
	var world := npc.get_world_3d()
	var best := 1.0
	var best_room := -1.0
	for side: float in [1.0, -1.0]:
		var shot := DialogueShots.frame(
			&"two", npc.global_position, Game.player.global_position, side
		)
		var room := DialogueShots.clear_of_walls(world, shot).distance_to(shot["look"])
		if room > best_room + 0.2:
			best_room = room
			best = side
	return best


func _cut(shot: StringName) -> void:
	var npc := _npc(entry.get("speaker", _partner))
	if npc == null:
		npc = _npc(_partner)
	if _camera == null or npc == null or not MissionHero.is_real():
		return
	var other := npc.global_position
	var hero := Game.player.global_position
	var ravi_speaks: bool = entry.get("speaker") == &"ravi"
	var framed := (
		DialogueShots.frame(shot, hero, other, -_side)
		if ravi_speaks
		else DialogueShots.frame(shot, other, hero, _side)
	)
	_camera.global_position = DialogueShots.clear_of_walls(npc.get_world_3d(), framed)
	_camera.look_at(framed["look"])
	_camera.fov = framed["fov"]
