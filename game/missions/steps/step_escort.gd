extends MissionStep
## Bring a person somewhere safely, on foot or in a vehicle. Data: ward, to,
## radius, waves (as in defend, times count from the start), meet (the ward
## waits until the player gets close).

const LEFT_BEHIND: float = 90.0
const LEFT_SECONDS: float = 16.0

var _ward: MissionPerson = null
var _foes: Array[MissionPerson] = []
var _wave: int = 0
var _behind: float = 0.0
var _met: bool = false


func _start() -> void:
	_ward = stage.person(data["ward"])
	_met = not data.get("meet", false)
	if _met:
		_join()
	else:
		mark("ward", _ward.position, _ward.display_name(), MissionMarkers.PERSON, 1.6)


func _join() -> void:
	_met = true
	unmark("ward")
	if _ward.mode != MissionPerson.Mode.RIDE:
		_ward.follow(float(data.get("gap", 2.5)))
	mark("goal", spot(data["to"]), data.get("label", data["text"]), run.color(), _radius())


func _tick(delta: float) -> void:
	if not _met:
		run.markers.follow(&"step_ward", _ward.position)
		if flat_gap(_ward.position, MissionHero.position()) < 3.5:
			_join()
			clock = 0.0
		return
	var waves: Array = data.get("waves", [])
	while MissionWaves.due(waves, _wave, clock):
		_foes.append_array(MissionWaves.spawn(stage, waves[_wave]["foes"], &"brawl"))
		if waves[_wave].has("say"):
			run.speak(waves[_wave]["say"], &"radio")
		_wave += 1
	var gap := flat_gap(_ward.position, MissionHero.position())
	_behind = _behind + delta if gap > LEFT_BEHIND else 0.0
	if _behind > LEFT_SECONDS:
		fail("Você deixou %s para trás." % _ward.display_name())
	elif hero_near(spot(data["to"]), _radius()) and gap < 12.0 and MissionHero.speed() < 2.5:
		done()


func _radius() -> float:
	return float(data.get("radius", 7.0))


func _stop() -> void:
	for foe in _foes:
		if not foe.down:
			foe.surrender()


func _autoplay(_delta: float) -> void:
	if not _met:
		MissionHero.put(_ward.position + Vector3(1.5, 0.0, 0.0))
		return
	var goal := spot(data["to"])
	MissionHero.put(goal)
	if _ward.mode == MissionPerson.Mode.FOLLOW:
		_ward.place(goal + Vector3(1.5, 0.0, 0.0), 0.0)
	for foe in _foes:
		if not foe.down:
			foe.surrender()
