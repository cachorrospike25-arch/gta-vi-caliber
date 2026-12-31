extends MissionStep
## A conversation. Data: scene; with (person id) and at (place) when the
## player has to walk up to someone; mode &"scene"/&"phone"/&"radio".
## Without `with` the scene starts by itself; with `auto` it starts as soon
## as the person is there and the player is close.

const LINE_UP: float = 2.0
const AUTO_RANGE: float = 9.0

var _speaking: bool = false
var _person: MissionPerson = null


func _start() -> void:
	if not data.has("with"):
		return
	var id: StringName = data["with"]
	_person = stage.person(id)
	if _person == null:
		_person = stage.add({"id": id, "cast": id, "at": data["at"]}) as MissionPerson
	if run.started_by_press and run.index == 0:
		run.started_by_press = false
		_speak()
		return
	var label := _person.display_name()
	_person.set_prompt(data.get("prompt", "Falar com %s" % label), _speak)
	mark("talk", _person.position, label, MissionMarkers.PERSON, 1.6)


func _tick(_delta: float) -> void:
	if _speaking:
		if not run.dialogue.active:
			done()
	elif _person != null:
		run.markers.follow(&"step_talk", _person.position)
		if data.get("auto", false) and _person.distance_to_hero() < AUTO_RANGE:
			if _person.is_live() or not MissionHero.is_real():
				_speak()
	elif not run.dialogue.active:
		_speak()


func _speak() -> void:
	if _speaking:
		return
	_speaking = true
	if _person != null:
		_person.clear_prompt()
		if _person.mode != MissionPerson.Mode.RIDE:
			_person.stand()
		unmark("talk")
	run.speak(data["scene"], data.get("mode", &"scene" if _person != null else &"radio"))


func _stop() -> void:
	if _person != null:
		_person.clear_prompt()


func _autoplay(_delta: float) -> void:
	if _speaking or _person == null:
		return
	MissionHero.step_out()
	MissionHero.put(_person.position + Vector3(0.0, 0.0, LINE_UP))
	if _person.is_live() or not MissionHero.is_real():
		_person.press()
