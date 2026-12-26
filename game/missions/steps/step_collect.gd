extends MissionStep
## Pick things up. Data: items: [{at, prop, name}], need (default: all),
## touch (true: walking or driving over it is enough), prompt.

var _props: Array[MissionProp] = []
var _found: int = 0


func _start() -> void:
	for i in (data["items"] as Array).size():
		var item: Dictionary = data["items"][i]
		if not StoryState.check(item.get("if", "")):
			continue
		var info := {
			"id": StringName("item_%d_%d" % [run.index, i]),
			"prop": item.get("prop", &"crate"),
			"at": item["at"],
		}
		var prop := stage.add(info) as MissionProp
		if not data.get("touch", false):
			prop.set_prompt(data.get("prompt", "Pegar"), _take.bind(prop))
		_props.append(prop)
		var label: String = item.get("name", data["text"])
		mark(String(prop.id), prop.position, label, run.color(), 1.4)


func _text(source: String) -> String:
	return "%s (%d/%d)" % [source, _found, _needed()] if _needed() > 1 else source


func _needed() -> int:
	return int(data.get("need", maxi(_props.size(), 1)))


func _tick(_delta: float) -> void:
	if not data.get("touch", false):
		return
	for prop in _props:
		var reach := 5.0 if MissionHero.is_driving() else TOUCH
		if not prop.picked and flat_gap(prop.position, MissionHero.position()) < reach:
			_take(prop)


func _take(prop: MissionProp) -> void:
	if prop.picked or status != Status.RUNNING:
		return
	prop.use_up()
	unmark(String(prop.id))
	_found += 1
	Sound.play(&"pickup")
	if _found >= _needed():
		done()
	else:
		run.announce(objective())


func _autoplay(_delta: float) -> void:
	for prop in _props:
		if not prop.picked:
			MissionHero.put(prop.position)
			if not data.get("touch", false):
				prop.press()
			return
