class_name MissionWaves
extends RefCounted
## Opponents that arrive over time: [{"at": 10, "foes": [...]}].


static func spawn(stage: MissionStage, list: Array, style: StringName) -> Array[MissionPerson]:
	var result: Array[MissionPerson] = []
	for info: Dictionary in list:
		if not StoryState.check(info.get("if", "")):
			continue
		var data := info.duplicate()
		if not data.has("id"):
			data["id"] = StringName("foe_%d" % stage.actors.size())
		if not data.has("role") and not data.has("cast"):
			data["role"] = &"worker"
		var foe := stage.add(data) as MissionPerson
		foe.fight(info.get("style", style))
		result.append(foe)
	return result


## Waves whose time has come; `cursor` is how many were already started.
static func due(waves: Array, cursor: int, clock: float) -> bool:
	return cursor < waves.size() and clock >= float(waves[cursor]["at"])
