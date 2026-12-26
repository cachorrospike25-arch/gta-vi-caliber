extends MissionStep
## Lose the police. Data: level (raises the wanted level at the start),
## to (optional: a place to reach once nobody is looking).

var _calm: bool = false


func _start() -> void:
	Police.enabled = true
	if data.has("level") and Police.level < int(data["level"]):
		Police.set_level(int(data["level"]))
	Sound.set_music(&"chase")


func _tick(_delta: float) -> void:
	if Police.level > 0:
		if _calm:
			_calm = false
			unmark("goal")
			run.announce(objective())
		return
	if not data.has("to"):
		done()
		return
	if not _calm:
		_calm = true
		Sound.set_music(&"mission")
		mark("goal", spot(data["to"]), data.get("label", "Ponto de encontro"), run.color(), 5.0)
		run.announce(data.get("after", "Vá ao ponto de encontro"))
	elif hero_near(spot(data["to"]), float(data.get("radius", 5.0))):
		done()


func _stop() -> void:
	Sound.set_music(&"mission")


func _autoplay(_delta: float) -> void:
	Police.clear()
	if data.has("to"):
		MissionHero.put(spot(data["to"]))
