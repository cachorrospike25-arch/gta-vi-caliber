class_name MissionLobby
extends Node3D
## Where missions begin: for everything available it keeps a map marker and
## the person or object that starts it. One offer per person at a time,
## campaign first.

const CHECK_SECONDS: float = 1.0

var stage: MissionStage = null

## Mission id -> {"actor": id, "place": Vector3}
var _offers: Dictionary = {}
var _timer: float = 0.0
var _open: bool = false


func _ready() -> void:
	stage = MissionStage.new()
	stage.name = "LobbyStage"
	add_child(stage)


func open() -> void:
	_open = true
	_timer = 0.0


## Hides every offer while a mission runs.
func close() -> void:
	_open = false
	for id: StringName in _offers.keys():
		_withdraw(id)


func tick(delta: float) -> void:
	if not _open:
		return
	stage.tick(delta)
	_timer -= delta
	if _timer <= 0.0:
		_timer = CHECK_SECONDS
		refresh()


func offers() -> Array[StringName]:
	var result: Array[StringName] = []
	result.assign(_offers.keys())
	return result


## Gives the person who starts a mission to the mission's own stage.
func hand_over(id: StringName, target: MissionStage) -> void:
	if not _offers.has(id):
		return
	var actor := stage.find(_offers[id]["actor"])
	if actor is MissionPerson:
		target.adopt(actor)


func refresh() -> void:
	var wanted: Dictionary = {}
	var taken: Dictionary = {}
	for mission in MissionDb.all():
		var start: Dictionary = mission.get("start", {})
		if start.is_empty() or start.has("auto") or not Missions.can_start(mission["id"]):
			continue
		var who: StringName = start.get("who", mission["id"])
		if not taken.has(who):
			taken[who] = true
			wanted[mission["id"]] = mission
	for id: StringName in _offers.keys():
		if not wanted.has(id):
			_withdraw(id)
	for id: StringName in wanted:
		if not _offers.has(id):
			_offer(wanted[id])


func _offer(mission: Dictionary) -> void:
	var id: StringName = mission["id"]
	var start: Dictionary = mission["start"]
	var info := {"at": start["at"], "id": start.get("who", StringName("start_" + String(id)))}
	if start.has("who"):
		info["cast"] = start["who"]
	else:
		info["prop"] = start.get("prop", &"radio")
	var actor := stage.add(info)
	var prompt: String = start.get("prompt", "")
	if prompt.is_empty() and actor is MissionPerson:
		prompt = "Falar com %s" % (actor as MissionPerson).display_name()
	actor.set_prompt(prompt, func() -> void: Missions.start(id))
	_offers[id] = {"actor": info["id"], "place": actor.position}
	var color := MissionMarkers.SIDE
	match mission["kind"]:
		&"main":
			color = MissionMarkers.MAIN
		&"race":
			color = MissionMarkers.RACE
		&"job":
			color = MissionMarkers.JOB
	Missions.markers.put(_marker(id), actor.position, mission["title"], color, 2.2)


func _withdraw(id: StringName) -> void:
	stage.remove(_offers[id]["actor"])
	_offers.erase(id)
	Missions.markers.drop(_marker(id))


func _marker(id: StringName) -> StringName:
	return StringName("start_" + String(id))
