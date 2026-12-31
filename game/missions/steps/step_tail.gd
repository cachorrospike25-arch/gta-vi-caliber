extends MissionStep
## Follow somebody without being noticed. Data: target (vehicle or person
## id), route (places), min and max distance, speed, style.

const SUSPICION_UP: float = 0.38
const SUSPICION_DOWN: float = 0.14
const LOST_SECONDS: float = 12.0

var _target: MissionActor = null
var _suspicion: float = 0.0
var _lost: float = 0.0


func _start() -> void:
	_target = stage.find(data["target"])
	var stops := MissionActions.points(data["route"])
	if _target is MissionVehicle:
		var car := _target as MissionVehicle
		car.drive(stops, data.get("style", &"calm"), float(data.get("speed", 10.0)))
	else:
		(_target as MissionPerson).walk(stops, float(data.get("speed", 1.5)))
	mark("target", _target.position, data.get("label", "Alvo"), MissionMarkers.RACE, 0.0)


func _tick(delta: float) -> void:
	run.markers.follow(&"step_target", _target.position)
	var gap := flat_gap(_target.position, MissionHero.position())
	_suspicion = clampf(_suspicion + suspicion_rate(gap, _near()) * delta, 0.0, 1.0)
	run.meter("Discrição", 1.0 - _suspicion)
	if _suspicion >= 1.0:
		fail(data.get("noticed", "Você foi notado."))
		return
	_lost = _lost + delta if gap > _far() else 0.0
	if _lost > LOST_SECONDS:
		fail("Você perdeu o alvo de vista.")
	elif _has_arrived():
		done()


## Change of suspicion per second at a distance. Pure, unit-tested.
static func suspicion_rate(gap: float, near: float) -> float:
	if gap >= near:
		return -SUSPICION_DOWN
	return SUSPICION_UP * (1.0 - gap / maxf(near, 0.1)) + 0.06


func _near() -> float:
	return float(data.get("min", 16.0 if _target is MissionVehicle else 6.0))


func _far() -> float:
	return float(data.get("max", 130.0 if _target is MissionVehicle else 45.0))


func _has_arrived() -> bool:
	if _target is MissionVehicle:
		return (_target as MissionVehicle).has_arrived()
	return (_target as MissionPerson).has_arrived()


func _stop() -> void:
	run.meter("", -1.0)


func _autoplay(_delta: float) -> void:
	var gap := lerpf(_near(), _far(), 0.35)
	MissionHero.put(_target.position + Vector3(gap, 0.0, 0.0))
