extends MissionStep
## Hands the objective to a script in missions/hooks: data["hook"] names it.
## The hook is a MissionStep too, so it has every helper of a normal step.

var _hook: MissionStep = null


func _start() -> void:
	_hook = MissionHooks.create(data["hook"])
	_hook.run = run
	_hook.stage = stage
	_hook.data = data
	_hook._start()


func _tick(delta: float) -> void:
	_hook.clock = clock
	_hook._tick(delta)
	if _hook.status == Status.DONE:
		done()
	elif _hook.status == Status.FAILED:
		fail(_hook.reason)


func _text(source: String) -> String:
	return _hook._text(source) if _hook != null else source


func _stop() -> void:
	_hook._stop()
	for id in _hook._marks:
		run.markers.drop(id)


func _autoplay(delta: float) -> void:
	_hook._autoplay(delta)
