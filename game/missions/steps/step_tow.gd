extends MissionStep
## Hook a broken vehicle and pull it. Data: target (vehicle id), to,
## category (towing vehicle, default any). The towed vehicle trails the
## player's on a virtual bar.

const HOOK_RANGE: float = 9.0
const BAR: float = 6.2

var _target: MissionVehicle = null
var _hooked: bool = false


func _start() -> void:
	_target = stage.vehicle(data["target"])
	mark("goal", _target.position, "Veículo parado", MissionMarkers.JOB, 4.0)


func _text(source: String) -> String:
	return source if _hooked else data.get("hook_text", "Encoste no veículo para engatar o guincho")


func _tick(delta: float) -> void:
	if not _hooked:
		if MissionHero.is_driving() and MissionHero.speed() < 2.5:
			if flat_gap(_target.position, MissionHero.position()) < HOOK_RANGE:
				_hook()
		return
	_pull(delta)
	if hero_near(spot(data["to"]), 9.0) and MissionHero.speed() < 2.0:
		done()


func _hook() -> void:
	_hooked = true
	mark("goal", spot(data["to"]), data.get("label", data["text"]), run.color(), 7.0)
	run.announce(objective())
	Sound.play_at(&"tow_hook", _target.position)
	if _target.is_live():
		_target.car().freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
		_target.car().freeze = true


## The towed vehicle points at the hitch and keeps the length of the bar.
func _pull(delta: float) -> void:
	var hitch := MissionHero.position() - MissionHero.facing() * 2.6
	var gap := _target.position - hitch
	gap.y = 0.0
	if gap.length() < 0.1:
		return
	var goal := hitch + gap.normalized() * BAR * 0.7
	goal.y = MissionHero.position().y
	var yaw := MissionPlace.yaw_toward(goal, hitch)
	var follow := clampf(delta * 9.0, 0.0, 1.0)
	_target.place(_target.position.lerp(goal, follow), lerp_angle(_target.yaw, yaw, follow))


func _stop() -> void:
	if _hooked and _target.is_live():
		_target.car().freeze = false


func _autoplay(_delta: float) -> void:
	if not MissionHero.is_driving():
		var info := {
			"id": &"bot_car", "car": &"pickup", "pos": _target.position + Vector3(6.0, 0.0, 0.0)
		}
		MissionHero.put(info["pos"] + Vector3(2.5, 0.0, 0.0))
		var car := stage.add(info) as MissionVehicle
		if car.is_live() or not MissionHero.is_real():
			MissionHero.board(car)
	elif not _hooked:
		MissionHero.put(_target.position + Vector3(6.0, 0.0, 0.0))
	else:
		MissionHero.put(spot(data["to"]))
