extends MissionStep
## Catch somebody who runs. Data: target (vehicle or person id), route,
## speed, catch (metres), hold (seconds within reach), lose (metres),
## escaped (text when they get to the end of the route).

const LOST_SECONDS: float = 14.0

var _target: MissionActor = null
var _held: float = 0.0
var _lost: float = 0.0


func _start() -> void:
	_target = stage.find(data["target"])
	var stops := MissionActions.points(data["route"])
	var on_foot := _target is MissionPerson
	var pace := float(data.get("speed", 4.4 if on_foot else 19.0))
	if on_foot:
		(_target as MissionPerson).walk(stops, pace)
	elif (_target as MissionVehicle).is_water():
		(_target as MissionVehicle).sail(stops, &"chase", pace)
	else:
		(_target as MissionVehicle).drive(stops, &"chase", pace)
	mark("target", _target.position, data.get("label", "Alvo"), MissionMarkers.DANGER, 0.0)
	Sound.set_music(&"chase")


func _tick(delta: float) -> void:
	run.markers.follow(&"step_target", _target.position)
	if _target.down or _is_crippled():
		_caught()
		return
	var gap := flat_gap(_target.position, MissionHero.position())
	_held = _held + delta if gap < _reach() else maxf(_held - delta * 0.5, 0.0)
	_lost = _lost + delta if gap > float(data.get("lose", 260.0)) else 0.0
	var hold := float(data.get("hold", 3.0))
	run.meter(data.get("meter_text", "Alcançar"), clampf(_held / hold, 0.0, 1.0))
	if _held >= hold:
		_caught()
	elif _lost > LOST_SECONDS:
		fail("Você perdeu o alvo.")
	elif _has_arrived():
		fail(data.get("escaped", "O alvo escapou."))


func _reach() -> float:
	return float(data.get("catch", 3.0 if _target is MissionPerson else 11.0))


func _is_crippled() -> bool:
	return _target is MissionVehicle and (_target as MissionVehicle).health() < 35.0


func _has_arrived() -> bool:
	if _target is MissionVehicle:
		return (_target as MissionVehicle).has_arrived()
	return (_target as MissionPerson).has_arrived()


func _caught() -> void:
	if _target is MissionVehicle:
		(_target as MissionVehicle).halt()
	else:
		(_target as MissionPerson).surrender()
	done()


func _stop() -> void:
	run.meter("", -1.0)
	Sound.set_music(&"mission")


func _autoplay(_delta: float) -> void:
	MissionHero.put(_target.position + Vector3(minf(_reach() * 0.6, 6.0), 0.0, 0.0))
