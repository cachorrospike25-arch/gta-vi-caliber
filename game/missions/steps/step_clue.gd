extends MissionStep
## Search an area. Data: center, radius, clues: [{at, prop, prompt, scene}],
## need. Only the area is marked on the map; the clues have to be found.

var _clues: Array[MissionProp] = []
var _found: int = 0


func _start() -> void:
	for i in (data["clues"] as Array).size():
		var clue: Dictionary = data["clues"][i]
		if not StoryState.check(clue.get("if", "")):
			continue
		var info := {
			"id": StringName("clue_%d_%d" % [run.index, i]),
			"prop": clue.get("prop", &"papers"),
			"at": clue["at"],
			"glow": clue.get("glow", true),
		}
		var prop := stage.add(info) as MissionProp
		prop.set_prompt(clue.get("prompt", "Examinar"), _examine.bind(prop, clue))
		_clues.append(prop)
	mark("area", spot(data["center"]), data.get("label", "Área de busca"), run.color(), 0.0)


func _text(source: String) -> String:
	return "%s (%d/%d)" % [source, _found, _needed()]


func _needed() -> int:
	return int(data.get("need", maxi(_clues.size(), 1)))


func _examine(prop: MissionProp, clue: Dictionary) -> void:
	if prop.picked or status != Status.RUNNING:
		return
	prop.picked = true
	prop.clear_prompt()
	_found += 1
	if clue.has("scene"):
		run.speak(clue["scene"], &"radio")
	if clue.has("give"):
		Missions.give_key_item(clue["give"])
	run.announce(objective())


func _tick(_delta: float) -> void:
	if _found >= _needed() and not run.dialogue.active:
		done()


func _autoplay(_delta: float) -> void:
	if run.dialogue.active:
		return
	for prop in _clues:
		if not prop.picked:
			MissionHero.step_out()
			MissionHero.put(prop.position)
			prop.press()
			return
