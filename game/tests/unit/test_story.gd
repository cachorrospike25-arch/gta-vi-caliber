extends RefCounted
## Mission data is complete: known steps, places, people, scenes and items.


func _each_step(visit: Callable) -> bool:
	for mission in MissionDb.all():
		for step: Dictionary in mission["steps"]:
			if not visit.call(mission, step):
				push_error("%s: bad step %s" % [mission["id"], step])
				return false
	return true


func test_steps_have_what_they_need() -> bool:
	return _each_step(
		func(_mission: Dictionary, step: Dictionary) -> bool:
			if not MissionSteps.SCRIPTS.has(step["type"]):
				return false
			for key: String in MissionSteps.REQUIRED[step["type"]]:
				if not step.has(key):
					return false
			return true
	)


func test_scenes_exist() -> bool:
	return _each_step(
		func(mission: Dictionary, step: Dictionary) -> bool:
			for key: String in ["scene", "say"]:
				if (
					step.has(key)
					and not MissionDb.scenes().has(StringName("%s.%s" % [mission["id"], step[key]]))
				):
					return false
			return true
	)


func test_speakers_are_in_the_cast() -> bool:
	for id: StringName in MissionDb.scenes():
		for entry: Dictionary in MissionDb.scene(id):
			if entry["kind"] == "line" and not Cast.PEOPLE.has(StringName(entry["speaker"])):
				push_error("%s: nobody is called %s" % [id, entry["speaker"]])
				return false
	return true


func test_starts_are_real_places() -> bool:
	for mission in MissionDb.all():
		if not MissionPlace.exists(mission["start"]["at"]):
			return false
	return true


func test_vehicles_wait_near_their_place() -> bool:
	for mission in MissionDb.all():
		for actor: Dictionary in mission.get("actors", []):
			var at: String = actor.get("at", "")
			if not at.ends_with(":road"):
				continue
			var door: Vector3 = PoiCatalog.get_poi(StringName(at.get_slice(":", 0)))["pos"]
			var gap := door.distance_to(MissionPlace.resolve(at).position)
			if gap > 90.0:
				push_error("%s: %s parks %d m away" % [mission["id"], at, roundi(gap)])
				return false
	return true


func test_rewards_name_real_items() -> bool:
	for mission in MissionDb.all():
		for item: StringName in mission.get("reward", {}).get("items", {}):
			if ItemDb.get_item(item) == null:
				return false
	return true
