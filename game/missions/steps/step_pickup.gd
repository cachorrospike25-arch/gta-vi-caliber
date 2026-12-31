extends MissionStep
## Pick people up with any vehicle: stop next to them. Data: who (ids),
## category (required vehicle category, optional).

const STOP_RANGE: float = 9.0

var _waiting: Array[StringName] = []


func _start() -> void:
	for id: StringName in data["who"]:
		var person := stage.person(id)
		if person == null or person.mode == MissionPerson.Mode.RIDE:
			continue
		_waiting.append(id)
		mark(String(id), person.position, person.display_name(), MissionMarkers.PERSON, 5.0)


func _text(source: String) -> String:
	var total: int = data["who"].size()
	return "%s (%d/%d)" % [source, total - _waiting.size(), total] if total > 1 else source


func _tick(_delta: float) -> void:
	if _waiting.is_empty():
		done()
		return
	if not _right_vehicle() or MissionHero.speed() > 2.5:
		return
	for id in _waiting:
		var person := stage.person(id)
		if flat_gap(person.position, MissionHero.position()) < STOP_RANGE:
			_waiting.erase(id)
			unmark(String(id))
			person.ride(null)
			run.announce(objective())
			return


func _right_vehicle() -> bool:
	if not MissionHero.is_driving():
		return false
	var car := MissionHero.vehicle_node()
	if car == null or car.spec == null or not data.has("category"):
		return true
	return car.spec.category == data["category"]


func _autoplay(_delta: float) -> void:
	if _waiting.is_empty():
		return
	var person := stage.person(_waiting[0])
	if not MissionHero.is_driving():
		var info := {
			"id": &"bot_car",
			"car": data.get("category", &"sedan"),
			"pos": person.position + Vector3(4.0, 0.0, 0.0)
		}
		MissionHero.put(info["pos"] + Vector3(2.5, 0.0, 0.0))
		var car := stage.add(info) as MissionVehicle
		if car.is_live() or not MissionHero.is_real():
			MissionHero.board(car)
		return
	MissionHero.put(person.position + Vector3(4.0, 0.0, 0.0))
