extends MissionStep
## Work under water. Data: points: [{at "deep:x,z", prop, prompt, scene}],
## air (seconds of breath), boat (vehicle id marked as the way back).

const SURFACE_MARGIN: float = 1.0
const REFILL_SECONDS: float = 2.5
const DROWN_DAMAGE: float = 9.0

var _props: Array[MissionProp] = []
var _found: int = 0
var _air: float = 1.0


func _start() -> void:
	for i in (data["points"] as Array).size():
		var point: Dictionary = data["points"][i]
		var info := {
			"id": StringName("dive_%d_%d" % [run.index, i]),
			"prop": point.get("prop", &"valve"),
			"at": point["at"],
			"reach": 3.2,
		}
		var prop := stage.add(info) as MissionProp
		prop.set_prompt(point.get("prompt", "Examinar"), _use.bind(prop, point))
		_props.append(prop)
		mark(String(prop.id), prop.position, point.get("label", "Mergulhar"), run.color(), 1.8)


func _text(source: String) -> String:
	return "%s (%d/%d)" % [source, _found, _props.size()]


func _tick(delta: float) -> void:
	_breathe(delta)
	if _found >= _props.size() and not run.dialogue.active:
		done()


func _breathe(delta: float) -> void:
	var hero := MissionHero.position()
	var surface := MapLayout.water_level_at(hero.x, hero.z)
	var under := surface > -INF and hero.y + 1.5 < surface - SURFACE_MARGIN
	if under:
		_air = maxf(_air - delta / float(data.get("air", 55.0)), 0.0)
	else:
		_air = minf(_air + delta / REFILL_SECONDS, 1.0)
	run.meter("Ar  %d%%" % roundi(_air * 100.0), _air)
	if _air <= 0.0:
		MissionHero.hurt(DROWN_DAMAGE * delta, &"drowning")


func _use(prop: MissionProp, point: Dictionary) -> void:
	if prop.picked or status != Status.RUNNING:
		return
	prop.picked = true
	prop.clear_prompt()
	unmark(String(prop.id))
	_found += 1
	if point.has("scene"):
		run.speak(point["scene"], &"radio")
	run.announce(objective())


func _stop() -> void:
	run.meter("", -1.0)


func _autoplay(_delta: float) -> void:
	if run.dialogue.active:
		return
	for prop in _props:
		if not prop.picked:
			MissionHero.step_out()
			MissionHero.put(prop.position)
			prop.press()
			return
