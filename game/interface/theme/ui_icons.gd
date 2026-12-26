class_name UiIcons
extends RefCounted
## Access to the icon set drawn by tools/interface/gen_icons.py. All icons are
## white on transparent, so callers tint them.

const DIR: String = "res://interface/icons/"
const FALLBACK: StringName = &"info"
const ITEM_CATEGORIES: Dictionary = {
	&"equipment": &"equipment",
	&"ammo": &"ammo",
	&"consumable": &"consumable",
	&"tool": &"tool",
	&"clothing": &"shirt",
	&"collectible": &"collectible",
	&"mission": &"document",
}
const VEHICLE_CATEGORIES: Dictionary = {
	&"moto_sport": &"moto",
	&"moto_urban": &"moto",
	&"truck": &"delivery",
	&"van": &"delivery",
	&"bus": &"delivery",
	&"service": &"delivery",
	&"taxi": &"taxi",
	&"police": &"police_car",
	&"ambulance": &"hospital",
	&"boat": &"boat",
}

static var _cache: Dictionary = {}


static func texture(id: StringName) -> Texture2D:
	if _cache.has(id):
		return _cache[id]
	var path := "%s%s.svg" % [DIR, id]
	if not ResourceLoader.exists(path):
		path = "%s%s.svg" % [DIR, FALLBACK]
	var loaded: Texture2D = load(path)
	_cache[id] = loaded
	return loaded


static func has_icon(id: StringName) -> bool:
	return ResourceLoader.exists("%s%s.svg" % [DIR, id])


## Icon of a map place. Kinds and icons share their names.
static func for_place(kind: StringName) -> Texture2D:
	return texture(kind)


## The item's own picture when its owner made one, else its category's icon.
static func for_item(item: ItemDef) -> Texture2D:
	if item == null:
		return texture(FALLBACK)
	if item.icon != "" and ResourceLoader.exists(item.icon):
		return load(item.icon)
	return texture(ITEM_CATEGORIES.get(item.category, FALLBACK))


static func for_vehicle(spec: VehicleSpec) -> Texture2D:
	if spec == null:
		return texture(&"car")
	return texture(VEHICLE_CATEGORIES.get(spec.category, &"car"))


static func for_weather(id: StringName, night: bool) -> Texture2D:
	match id:
		&"clear":
			return texture(&"moon" if night else &"sun")
		&"cloudy", &"fog", &"rain", &"storm":
			return texture(id)
	return texture(&"cloud")
