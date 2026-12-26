extends MissionStep
## Get somewhere without raising the alarm. Data: to; prompt and prop (use
## something there) or radius (just arrive); guards: [{id, path, role}];
## reach (sight, metres); alarm &"fail" or &"fight".

const COOL_DOWN: float = 0.22
const EYE: Vector3 = Vector3(0.0, 1.55, 0.0)

var _guards: Array[MissionPerson] = []
var _alarm: float = 0.0
var _raised: bool = false
var _target: MissionProp = null
var _used: bool = false


func _start() -> void:
	for info: Dictionary in data["guards"]:
		if not StoryState.check(info.get("if", "")):
			continue
		var actor := {"id": info["id"], "role": info.get("role", &"worker"), "at": info["path"][0]}
		var guard := stage.add(actor) as MissionPerson
		var points := MissionActions.points(info["path"])
		if points.size() > 1:
			guard.walk(points, float(info.get("speed", 1.3)), true)
		_guards.append(guard)
	if data.has("prompt"):
		var info := {
			"id": StringName("goal_%d" % run.index),
			"prop": data.get("prop", &"papers"),
			"at": data["to"]
		}
		_target = stage.add(info) as MissionProp
		_target.set_prompt(data["prompt"], func() -> void: _used = true)
	mark("goal", spot(data["to"]), data.get("label", data["text"]), run.color(), 1.6)


func _tick(delta: float) -> void:
	if not _raised:
		_watch(delta)
	var there := _used if _target != null else hero_near(spot(data["to"]), _radius())
	if there and status == Status.RUNNING:
		run.counters["alarm"] = 1 if _raised else 0
		done()


func _radius() -> float:
	return float(data.get("radius", 3.0))


func _watch(delta: float) -> void:
	var hero := MissionHero.position()
	var conditions := Sight.conditions()
	var worst := 0.0
	for guard in _guards:
		if guard.down or not (guard.is_live() or not MissionHero.is_real()):
			continue
		var forward := Vector3.FORWARD.rotated(Vector3.UP, guard.yaw)
		var reach := float(data.get("reach", 24.0))
		var rate := Sight.exposure(guard.position, forward, hero, reach, conditions)
		if rate > worst and NpcBridge.can_see(stage, guard.position + EYE, hero + Vector3.UP):
			worst = rate
	_alarm = clampf(_alarm + (worst if worst > 0.0 else -COOL_DOWN) * delta, 0.0, 1.0)
	run.meter("Discrição", 1.0 - _alarm)
	if _alarm >= 1.0:
		_raise()


func _raise() -> void:
	_raised = true
	if data.get("alarm", &"fail") == &"fail":
		fail(data.get("noticed", "Deram o alarme."))
		return
	run.meter("", -1.0)
	Sound.play_at(&"alarm", MissionHero.position())
	Sound.set_music(&"chase")
	run.announce(data.get("alarm_text", "Alarme! Termine e saia daí"))
	for guard in _guards:
		if not guard.down:
			guard.fight()


func _stop() -> void:
	run.meter("", -1.0)
	if _raised:
		Sound.set_music(&"mission")
	for guard in _guards:
		if guard.mode == MissionPerson.Mode.FIGHT and status != Status.RUNNING:
			guard.stand()


func _autoplay(_delta: float) -> void:
	MissionHero.step_out()
	MissionHero.put(spot(data["to"]))
	if _target != null and (_target.is_live() or not MissionHero.is_real()):
		_target.press()
