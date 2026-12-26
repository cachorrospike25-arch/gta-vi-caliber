extends MissionStep
## Reach people in trouble in the water and bring them to safety. Data: who
## (person ids already in the stage), to (place), strength (seconds each one
## can hold on).

const REACH: float = 4.5

var _waiting: Array[StringName] = []
var _carried: Array[StringName] = []
var _left: float = 90.0


func _start() -> void:
	for id: StringName in data["who"]:
		_waiting.append(id)
		var person := stage.person(id)
		mark(String(id), person.position, person.display_name(), MissionMarkers.DANGER, 2.5)
	_left = float(data.get("strength", 90.0))


func _text(source: String) -> String:
	if _waiting.is_empty():
		return data.get("back", "Leve para a areia")
	var total: int = data["who"].size()
	return "%s (%d/%d)" % [source, total - _waiting.size(), total] if total > 1 else source


func _tick(delta: float) -> void:
	if not _waiting.is_empty():
		_left -= delta
		run.meter("Fôlego de quem espera", _left / float(data.get("strength", 90.0)))
		if _left <= 0.0:
			fail(data.get("late", "Outro barco chegou antes de você. Por pouco."))
			return
		_look_for_people()
	elif hero_near(spot(data["to"]), float(data.get("radius", 8.0))):
		done()


func _look_for_people() -> void:
	for id in _waiting:
		var person := stage.person(id)
		if flat_gap(person.position, MissionHero.position()) > REACH:
			continue
		_waiting.erase(id)
		_carried.append(id)
		unmark(String(id))
		if MissionHero.is_driving():
			person.ride(null)
		else:
			person.follow(1.4)
		if _waiting.is_empty():
			run.meter("", -1.0)
			mark("goal", spot(data["to"]), data.get("label", "Areia"), run.color(), 7.0)
		run.announce(_text(data["text"]))
		return


func _stop() -> void:
	run.meter("", -1.0)
	for id in _carried:
		stage.person(id).get_out()


func _autoplay(_delta: float) -> void:
	if not _waiting.is_empty():
		MissionHero.put(stage.person(_waiting[0]).position)
	else:
		MissionHero.put(spot(data["to"]))
