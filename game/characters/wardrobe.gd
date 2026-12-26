class_name Wardrobe
extends RefCounted
## Catalogue of everything a person can wear, for shops, saves and the
## character factory. Several items may share one mesh with other fabric,
## colours, motif or print. Hair and beards for the barber are at the end.

const SLOTS: Array[StringName] = [&"top", &"outer", &"bottom", &"shoes", &"hat", &"glasses", &"bag"]
const MALE := &"male"
const FEMALE := &"female"


## Every garment: id -> data. Keys: slot, name, price, bodies, mesh, fabric,
## colors (up to three defaults), tier 0..3, tags, and optional pattern,
## print, back_print, scale.
static func garments() -> Dictionary:
	return WardrobeData.GARMENTS


static func garment(id: StringName) -> Dictionary:
	return WardrobeData.GARMENTS.get(id, {})


## Ids for a slot that fit a body, cheapest first.
static func in_slot(slot: StringName, body: StringName = &"") -> Array[StringName]:
	var result: Array[StringName] = []
	for id: StringName in WardrobeData.GARMENTS:
		var data: Dictionary = WardrobeData.GARMENTS[id]
		if data["slot"] == slot and fits(id, body):
			result.append(id)
	result.sort_custom(
		func(a: StringName, b: StringName) -> bool: return garment(a)["price"] < garment(b)["price"]
	)
	return result


static func fits(id: StringName, body: StringName) -> bool:
	var data := garment(id)
	if data.is_empty():
		return false
	return body == &"" or not data.has("bodies") or data["bodies"] == body


## Ids tagged for a role or style (&"beach", &"police", &"formal" ...).
static func tagged(
	tag: StringName, slot: StringName = &"", body: StringName = &""
) -> Array[StringName]:
	var result: Array[StringName] = []
	for id: StringName in WardrobeData.GARMENTS:
		var data: Dictionary = WardrobeData.GARMENTS[id]
		if slot != &"" and data["slot"] != slot:
			continue
		if tag in data.get("tags", []) and fits(id, body):
			result.append(id)
	return result


## What an outfit has in a slot, always as {"id", "color", ...}. A plain id is
## accepted too; an empty slot gives {}.
static func worn(outfit: Dictionary, slot: StringName) -> Dictionary:
	var entry: Variant = outfit.get(slot)
	if entry is Dictionary:
		return entry
	if entry is String or entry is StringName:
		return wear(StringName(entry))
	return {}


## Entry for CharacterProfile.outfit with the default colours of an item.
static func wear(id: StringName, color: Color = Color(-1, 0, 0)) -> Dictionary:
	var data := garment(id)
	var colors: Array = data.get("colors", [])
	var entry := {"id": id, "color": color}
	if color.r < 0.0:
		entry["color"] = colors[0] if colors.size() > 0 else Color.GRAY
	return entry


## Hairstyles for the barber: id -> {name, price, bodies}.
static func hairstyles(body: StringName = &"") -> Dictionary:
	var result := {}
	for id: StringName in WardrobeData.HAIR:
		var data: Dictionary = WardrobeData.HAIR[id]
		if body == &"" or not data.has("bodies") or data["bodies"] == body:
			result[id] = data
	return result


static func beards() -> Dictionary:
	return WardrobeData.BEARDS


static func hair_colors() -> Dictionary:
	return WardrobeData.HAIR_COLORS
