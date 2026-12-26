class_name MissionActions
extends RefCounted
## Things that happen at once around a step: {"weather": &"rain"},
## {"give": &"lista"}, {"walk": [&"zeca", ["rest_cardume"], 1.6]}...
## Each action is a dictionary with one key from KEYS (plus "if").

const KEYS: Array[String] = [
	"hour",
	"weather",
	"cash",
	"give",
	"take",
	"flag",
	"rep",
	"wanted",
	"police",
	"add",
	"drop",
	"act",
	"walk",
	"stand",
	"follow",
	"ride",
	"out",
	"drive",
	"sail",
	"halt",
	"notify",
	"phone",
	"sound",
	"music",
	"danger",
	"stat",
	"headline",
	"item",
	"blackout",
]


static func perform(list: Array, run: MissionRun) -> void:
	for action: Dictionary in list:
		if StoryState.check(action.get("if", "")):
			_perform(action, run)


static func _perform(action: Dictionary, run: MissionRun) -> void:
	for key: String in action:
		var value: Variant = action[key]
		if key in ["hour", "weather", "sound", "music", "danger", "blackout", "stat"]:
			_world(key, value)
		elif key in ["cash", "give", "take", "flag", "rep", "notify", "phone", "headline", "item"]:
			_story(key, value)
		elif key == "wanted":
			Police.enabled = true
			Police.set_level(value)
		elif key == "police":
			Police.enabled = value
		elif key == "add":
			run.stage.add(value)
		elif key != "if":
			_people(key, value, run.stage)


static func _world(key: String, value: Variant) -> void:
	match key:
		"hour":
			var ahead := fposmod(float(value) - Clock.hour(), 24.0)
			if ahead > 0.02:
				Clock.advance(ahead * 60.0)
		"weather":
			Weather.set_weather(value)
		"sound":
			Sound.play(value)
		"music":
			Sound.set_music(value)
		"danger":
			var at := MissionPlace.resolve(value[0]).position
			Events.danger_raised.emit(at, float(value[1]), float(value[2]))
		"stat":
			Game.add_stat(value)
		"blackout":
			Missions.blackout_region = value


static func _story(key: String, value: Variant) -> void:
	match key:
		"cash":
			if value >= 0:
				Economy.earn(value, "Missão")
			else:
				Economy.spend(mini(-value, Economy.cash + Economy.bank), "Missão")
		"give":
			Missions.give_key_item(value)
		"take":
			Missions.take_key_item(value)
		"flag":
			for flag: StringName in value:
				StoryState.draft[flag] = value[flag]
		"rep":
			for region: StringName in value:
				Reputation.change(region, value[region])
		"notify":
			Events.notify.emit(value, &"info")
		"phone":
			Missions.phone.deliver(value)
		"headline":
			Missions.newspaper.publish(value)
		"item":
			if ItemDb.get_item(value) != null:
				Inventory.add(value)


static func _people(key: String, value: Variant, stage: MissionStage) -> void:
	match key:
		"drop":
			stage.remove(value)
		"act":
			var actor := stage.person(value[0])
			if actor != null:
				actor.act(value[1])
		"walk":
			var walker := stage.person(value[0])
			if walker != null:
				walker.walk(points(value[1]), float(value[2]) if value.size() > 2 else 1.6)
		"stand":
			if stage.person(value) != null:
				stage.person(value).stand()
		"follow":
			if stage.person(value) != null:
				stage.person(value).follow()
		"ride":
			if stage.person(value[0]) != null:
				stage.person(value[0]).ride(stage.vehicle(value[1]) if value.size() > 1 else null)
		"out":
			if stage.person(value) != null:
				stage.person(value).get_out()
		"halt":
			if stage.vehicle(value) != null:
				stage.vehicle(value).halt()
		"drive", "sail":
			_send_vehicle(key, value, stage)


static func _send_vehicle(key: String, value: Array, stage: MissionStage) -> void:
	var car := stage.vehicle(value[0])
	if car == null:
		return
	var style: StringName = value[2] if value.size() > 2 else &"calm"
	var speed := float(value[3]) if value.size() > 3 else 12.0
	if key == "drive":
		car.drive(points(value[1]), style, speed)
	else:
		car.sail(points(value[1]), style, speed)


## Place strings to positions.
static func points(places: Array) -> Array[Vector3]:
	var result: Array[Vector3] = []
	for text: String in places:
		result.append(MissionPlace.resolve(text).position)
	return result
