extends MissionStep
## Let passengers out at a place. Data: who, to, walk_to (where they go).


func _start() -> void:
	mark("goal", spot(data["to"]), data.get("label", data["text"]), run.color(), _radius())


func _radius() -> float:
	return float(data.get("radius", 7.0))


func _tick(_delta: float) -> void:
	if not hero_near(spot(data["to"]), _radius()) or MissionHero.speed() > 2.0:
		return
	var offset := 0.0
	for id: StringName in data["who"]:
		var person := stage.person(id)
		if person == null:
			continue
		person.get_out(MissionHero.position() + Vector3(2.4, 0.0, offset))
		offset += 1.3
		if data.has("walk_to"):
			person.walk(MissionActions.points([data["walk_to"]]))
	done()


func _autoplay(_delta: float) -> void:
	MissionHero.put(spot(data["to"]))
