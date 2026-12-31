extends MissionStep
## Wait for an hour of the day. Data: until (hour), at (place where the
## player can sit and let time pass), prompt.

var _seat: MissionProp = null
var _skipping: bool = false


func _start() -> void:
	if not data.has("at"):
		return
	_seat = stage.add({"id": &"wait_seat", "prop": &"lantern", "at": data["at"]}) as MissionProp
	_seat.set_prompt(data.get("prompt", "Esperar até as %dh" % int(data["until"])), _skip)
	mark("goal", _seat.position, data.get("label", "Esperar"), run.color(), 2.0)


func _tick(_delta: float) -> void:
	if not _skipping and hours_left(Clock.hour(), float(data["until"])) > 23.0:
		done()


## Hours from now until the target hour, 0..24.
static func hours_left(now: float, target: float) -> float:
	return fposmod(target - now, 24.0)


func _skip() -> void:
	if _skipping:
		return
	_skipping = true
	if run.overlay != null and MissionHero.is_real():
		await run.overlay.fade_out(0.6)
	if status != Status.RUNNING:
		return
	Clock.advance(hours_left(Clock.hour(), float(data["until"])) * 60.0 + 1.0)
	if run.overlay != null:
		run.overlay.fade_in(0.9)
	done()


func _stop() -> void:
	stage.remove(&"wait_seat")


func _autoplay(_delta: float) -> void:
	if _seat != null:
		MissionHero.step_out()
		MissionHero.put(_seat.position)
	_skip()
