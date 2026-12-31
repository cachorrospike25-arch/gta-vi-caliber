extends MissionStep
## Race through gates against rivals or the clock. Data: gates (places),
## laps, rivals: [{name, car, speed}], rank (worst place that still wins),
## water (boats), gate_radius. The player must already sit in a vehicle.

const HERO: StringName = &"hero"
const COUNTDOWN: float = 3.0
const GRID_GAP: float = 9.0

var _tracker: RaceTracker = null
var _rivals: Dictionary = {}
var _started: bool = false
var _last_count: int = 4
var _time: float = 0.0


func _start() -> void:
	var gates := MissionActions.points(data["gates"])
	var radius := float(data.get("gate_radius", 26.0 if data.get("water", false) else 15.0))
	_tracker = RaceTracker.new(gates, int(data.get("laps", 1)), radius)
	_tracker.enter(HERO)
	_place_rivals(gates)
	_show_gate()
	Sound.set_music(&"chase")


func _place_rivals(gates: Array[Vector3]) -> void:
	var from := MissionHero.position()
	var ahead := from.direction_to(gates[0]).slide(Vector3.UP).normalized()
	var side := ahead.cross(Vector3.UP)
	var list: Array = data.get("rivals", [])
	for i in list.size():
		var info: Dictionary = list[i]
		var row := floorf(i / 2.0) + 1.0
		var spot_at := from - ahead * GRID_GAP * row + side * (3.4 if i % 2 == 0 else -0.4)
		var id := StringName("rival_%d" % i)
		var actor := {
			"id": id,
			"car": info.get("car", &"sport"),
			"pos": spot_at,
			"yaw": atan2(-ahead.x, -ahead.z),
			"variant": i,
			"color": info.get("color", "#D9A72E"),
			"water": data.get("water", false),
			"tough": 3.0,
		}
		_rivals[id] = stage.add(actor) as MissionVehicle
		_tracker.enter(id)
		mark(String(id), spot_at, info.get("name", "Rival"), MissionMarkers.DANGER, 0.0)


func _tick(delta: float) -> void:
	if not _started:
		_count_in()
		return
	_time += delta
	for id: StringName in _rivals:
		var car: MissionVehicle = _rivals[id]
		_tracker.update(id, car.position)
		run.markers.follow(StringName("step_" + String(id)), car.position)
	if _tracker.update(HERO, MissionHero.position()):
		Sound.play(&"checkpoint")
		if _tracker.has_finished(HERO):
			_finish_line()
			return
		_show_gate()
	run.meter(_status_text(), 1.0 - float(_tracker.passed(HERO)) / _tracker.total())


func _count_in() -> void:
	var left := ceili(COUNTDOWN - clock)
	if left == _last_count:
		return
	_last_count = left
	if left > 0:
		run.flash(str(left))
		return
	_started = true
	run.flash("JÁ!")
	var gates := _tracker.gates
	for id: StringName in _rivals:
		var car: MissionVehicle = _rivals[id]
		var index := String(id).get_slice("_", 1).to_int()
		var speed := float(data["rivals"][index].get("speed", 17.0))
		var stops: Array[Vector3] = []
		for _lap in _tracker.laps:
			stops.append_array(gates)
		if data.get("water", false) or data.get("offroad", false):
			car.sail(stops, &"chase", speed)
		else:
			car.drive(stops, &"chase", speed)


func _status_text() -> String:
	var clock_text := "%d:%02d" % [int(_time) / 60, int(_time) % 60]
	var text := "%dº de %d   %s" % [_tracker.rank(HERO), _rivals.size() + 1, clock_text]
	if _tracker.laps > 1:
		text += "   volta %d/%d" % [_tracker.lap(HERO), _tracker.laps]
	return text


func _show_gate() -> void:
	var gate := _tracker.next_gate(HERO)
	mark("gate", gate, "Portão %d" % (_tracker.passed(HERO) + 1), MissionMarkers.RACE, 7.0)


func _finish_line() -> void:
	var place := _tracker.rank(HERO)
	run.counters["rank"] = place
	run.counters["time"] = _time
	Missions.journal.record_race(run.id(), _time, place)
	if place <= int(data.get("rank", 1)):
		done()
	else:
		fail("Você chegou em %dº lugar." % place)


func _stop() -> void:
	run.meter("", -1.0)
	for car: MissionVehicle in _rivals.values():
		car.halt()
	Sound.set_music(&"mission")


func _autoplay(_delta: float) -> void:
	if _started and not _tracker.has_finished(HERO):
		MissionHero.put(_tracker.next_gate(HERO))
