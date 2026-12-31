extends MissionStep
## Use something at a place. Data: at; prompt; prop (model shown there) or
## actor (id); hold (seconds of work, the player has to stay close);
## need (key item that is used up).

var _target: MissionActor = null
var _own_prop: bool = false
var _progress: float = -1.0


func _start() -> void:
	if data.has("actor"):
		_target = stage.find(data["actor"])
	else:
		_own_prop = true
		_target = stage.add(
			{"id": _prop_id(), "prop": data.get("prop", &"toolbox"), "at": data["at"], "reach": 2.6}
		)
	_target.set_prompt(data["prompt"], _begin_work)
	mark("goal", _target.position, data.get("label", data["prompt"]), run.color(), 1.6)


func _tick(delta: float) -> void:
	if _progress < 0.0:
		return
	var total := maxf(float(data.get("hold", 0.0)), 0.01)
	if not hero_near(_target.position, 3.6):
		_progress = -1.0
		run.meter("", -1.0)
		_target.set_prompt(data["prompt"], _begin_work)
		return
	_progress += delta
	run.meter(data.get("work", data["prompt"]), clampf(_progress / total, 0.0, 1.0))
	if _progress >= total:
		if data.has("need"):
			Missions.take_key_item(data["need"])
		done()


func _begin_work() -> void:
	_progress = 0.0
	_target.clear_prompt()
	var rig := NpcBridge.hero_rig()
	if rig != null:
		rig.play_action(&"interact")


func _prop_id() -> StringName:
	return StringName("use_%d" % run.index)


func _stop() -> void:
	run.meter("", -1.0)
	if _target != null:
		_target.clear_prompt()
	if _own_prop and not data.get("stays", true):
		stage.remove(_prop_id())


func _autoplay(_delta: float) -> void:
	MissionHero.step_out()
	MissionHero.put(_target.position)
	if _progress < 0.0:
		_target.press()
