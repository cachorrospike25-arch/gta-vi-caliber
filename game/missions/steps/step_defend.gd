extends MissionStep
## Hold a place for some seconds. Data: center, radius, seconds, waves:
## [{at, foes, say}], ward (person who must stay well), style.

const AWAY_SECONDS: float = 14.0

var _foes: Array[MissionPerson] = []
var _wave: int = 0
var _away: float = 0.0


func _start() -> void:
	mark("goal", spot(data["center"]), data.get("label", "Defender"), run.color(), _radius())
	Sound.set_music(&"chase")


func _radius() -> float:
	return float(data.get("radius", 26.0))


func _tick(delta: float) -> void:
	var waves: Array = data.get("waves", [])
	while MissionWaves.due(waves, _wave, clock):
		var wave: Dictionary = waves[_wave]
		_foes.append_array(MissionWaves.spawn(stage, wave["foes"], data.get("style", &"brawl")))
		if wave.has("say"):
			run.speak(wave["say"], &"radio")
		_wave += 1
	var left := float(data["seconds"]) - clock
	run.meter(data.get("meter_text", "Resistir"), clampf(left / float(data["seconds"]), 0.0, 1.0))
	_away = _away + delta if not hero_near(spot(data["center"]), _radius() * 1.6) else 0.0
	if _away > AWAY_SECONDS:
		fail(data.get("left", "Você abandonou o lugar."))
	elif left <= 0.0 and _wave >= waves.size() and _standing() == 0:
		done()
	elif left < -40.0:
		done()


func _standing() -> int:
	return _foes.filter(func(foe: MissionPerson) -> bool: return not foe.down).size()


func _stop() -> void:
	run.meter("", -1.0)
	for foe in _foes:
		if not foe.down:
			foe.surrender()
	Sound.set_music(&"mission")


func _autoplay(_delta: float) -> void:
	MissionHero.put(spot(data["center"]))
	for foe in _foes:
		if not foe.down:
			foe.surrender()
			return
