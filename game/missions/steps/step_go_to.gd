extends MissionStep
## Reach a place. Data: to, radius, foot (true: leave the vehicle first).


func _start() -> void:
	var goal := spot(data["to"])
	mark("goal", goal, data.get("label", data["text"]), run.color(), _radius())


func _tick(_delta: float) -> void:
	if data.get("foot", false) and MissionHero.is_driving():
		return
	if hero_near(spot(data["to"]), _radius()):
		done()


func _radius() -> float:
	return float(data.get("radius", 3.0))


func _autoplay(_delta: float) -> void:
	if data.get("foot", false):
		MissionHero.step_out()
	MissionHero.put(spot(data["to"]))
