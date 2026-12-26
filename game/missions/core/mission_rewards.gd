class_name MissionRewards
extends RefCounted
## Pays a mission: {"cash": 500, "rep": {"hill": 8}, "items": {"water": 2},
## "keys": [&"carta"], "flags": {...}, "vehicle": {"spec", "color"},
## "per_cargo": true (cash shrinks with a damaged load)}.


static func pay(reward: Dictionary, counters: Dictionary) -> void:
	var cash := int(reward.get("cash", 0))
	if reward.get("per_cargo", false):
		cash = roundi(cash * clampf(float(counters.get("cargo", 1.0)) + 0.1, 0.4, 1.0))
	if cash > 0:
		Economy.earn(cash, "Missão")
	for region: StringName in reward.get("rep", {}):
		Reputation.change(region, reward["rep"][region])
	for item: StringName in reward.get("items", {}):
		if ItemDb.get_item(item) != null:
			Inventory.add(item, reward["items"][item])
	for key: StringName in reward.get("keys", []):
		Missions.give_key_item(key)
	for flag: StringName in reward.get("flags", {}):
		Game.set_flag(flag, reward["flags"][flag])
	if reward.has("vehicle"):
		_give_vehicle(reward["vehicle"])


static func _give_vehicle(info: Dictionary) -> void:
	var custom := {}
	if info.has("color"):
		custom["color"] = Color.html(info["color"])
	var spec := MissionVehicle.pick_spec(info["spec"])
	Garage.add_vehicle(spec, custom, info.get("garage", &"home_workshop"))
	var model := VehicleCatalog.get_spec(spec)
	Events.notify.emit("%s está na sua garagem" % model.full_name(), &"success")
