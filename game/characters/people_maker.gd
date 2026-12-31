class_name PeopleMaker
extends RefCounted
## Random adults of the island: body, skin, hair and clothes that go
## together, chosen by role and by how wealthy the neighbourhood is.

const SKIN: Array[Color] = [
	Color(0.86, 0.68, 0.56),
	Color(0.78, 0.58, 0.44),
	Color(0.68, 0.48, 0.35),
	Color(0.56, 0.38, 0.27),
	Color(0.43, 0.28, 0.19),
	Color(0.31, 0.195, 0.135),
	Color(0.21, 0.13, 0.09),
]
const HAIR_COLORS: Array[StringName] = [&"black", &"black", &"dark_brown", &"brown", &"light_brown"]
const RARE_HAIR: Array[StringName] = [&"blond", &"red", &"teal", &"wine"]
## Hair that fits darker skin more often than not.
const COILED: Array[StringName] = [
	&"afro", &"short_afro", &"cornrows", &"braids", &"locs", &"buzz", &"fade", &"bald", &"curly"
]
const CLOTH: Array[Color] = [
	Color(0.84, 0.83, 0.79),
	Color(0.045, 0.05, 0.06),
	Color(0.08, 0.13, 0.24),
	Color(0.10, 0.30, 0.32),
	Color(0.52, 0.17, 0.10),
	Color(0.70, 0.45, 0.13),
	Color(0.26, 0.31, 0.20),
	Color(0.42, 0.43, 0.44),
	Color(0.55, 0.36, 0.38),
	Color(0.20, 0.36, 0.55),
	Color(0.40, 0.10, 0.18),
	Color(0.72, 0.63, 0.47),
]
## Role -> tags its clothes must have, in order of preference.
const STYLES: Dictionary = {
	&"civilian": [&"casual"],
	&"business": [&"business"],
	&"worker": [&"worker"],
	&"beach": [&"beach"],
	&"rural": [&"rural", &"casual"],
	&"police": [&"police"],
	&"medic": [&"medic"],
	&"tactical": [&"tactical"],
	&"security": [&"security"],
	&"shopkeeper": [&"business", &"casual"],
}
const UNIFORMED: Array[StringName] = [&"police", &"medic", &"tactical", &"security", &"worker"]


static func make(dice: RandomNumberGenerator, role: StringName, wealth: float) -> CharacterProfile:
	var person := CharacterProfile.new()
	person.role = role
	person.face_seed = dice.randi()
	person.body = &"female" if dice.randf() < (0.3 if role in UNIFORMED else 0.5) else &"male"
	person.height = clampf(dice.randfn(1.0, 0.035), 0.92, 1.1)
	person.weight = clampf(dice.randfn(0.5, 0.17), 0.1, 0.95)
	person.muscle = clampf(dice.randfn(0.6 if role in UNIFORMED else 0.45, 0.16), 0.1, 0.95)
	person.age = clampf(dice.randf() * dice.randf_range(0.5, 1.0), 0.04, 0.95)
	if role in UNIFORMED:
		person.age = minf(person.age, 0.55)
	var tone := dice.randf() * (SKIN.size() - 1.001)
	person.skin_tone = SKIN[int(tone)].lerp(SKIN[int(tone) + 1], fposmod(tone, 1.0))
	person.eye_color = Color(0.17, 0.09, 0.04).lerp(Color(0.36, 0.25, 0.12), dice.randf() * 0.6)
	if tone < 1.6 and dice.randf() < 0.3:
		person.eye_color = Color(0.26, 0.36, 0.36)
	dress_hair(person, dice, tone)
	dress(person, dice, wealth)
	return person


static func dress_hair(person: CharacterProfile, dice: RandomNumberGenerator, tone: float) -> void:
	var options: Array[StringName] = []
	for style: StringName in Wardrobe.hairstyles(person.body):
		var coiled := style in COILED
		if coiled == (tone > 2.6) or dice.randf() < 0.25:
			options.append(style)
	if person.body == &"female":
		options.erase(&"bald")
		options.erase(&"receding")
	person.hair_style = options[dice.randi() % options.size()] if options.size() > 0 else &"short"
	var shade: StringName = HAIR_COLORS[dice.randi() % HAIR_COLORS.size()]
	if tone > 2.6:
		shade = &"black"
	elif dice.randf() < 0.12:
		shade = RARE_HAIR[dice.randi() % RARE_HAIR.size()]
	person.hair_color = Wardrobe.hair_colors()[shade]["color"]
	if person.body == &"male" and dice.randf() < 0.55:
		var beards: Array = Wardrobe.beards().keys()
		person.facial_hair = beards[dice.randi() % (beards.size() - 1)]


static func dress(person: CharacterProfile, dice: RandomNumberGenerator, wealth: float) -> void:
	person.outfit = {}
	for slot: StringName in [&"top", &"bottom", &"shoes"]:
		var options := _options(person, slot, wealth)
		if options.is_empty():
			continue
		var id: StringName = options[dice.randi() % options.size()]
		var entry := Wardrobe.wear(id)
		if person.role not in UNIFORMED and slot != &"shoes" and dice.randf() < 0.75:
			var plain: bool = not Wardrobe.garment(id).has("pattern")
			if slot == &"top" and plain:
				entry["color"] = _shade(CLOTH[dice.randi() % CLOTH.size()], dice)
			elif slot == &"bottom":
				entry["color"] = _shade(entry["color"], dice)
		person.outfit[slot] = entry


static func _options(
	person: CharacterProfile, slot: StringName, wealth: float
) -> Array[StringName]:
	for tag: StringName in STYLES.get(person.role, [&"casual"]):
		var found := Wardrobe.tagged(tag, slot, person.body)
		var fitting := found.filter(
			func(id: StringName) -> bool:
				var tier: int = Wardrobe.garment(id).get("tier", 0)
				return tier <= 1 or wealth > 0.35
		)
		if not fitting.is_empty():
			return fitting
		if not found.is_empty():
			return found
	return Wardrobe.tagged(&"casual", slot, person.body)


static func _shade(color: Color, dice: RandomNumberGenerator) -> Color:
	var shift := dice.randf_range(-0.25, 0.25)
	return color.lightened(shift) if shift > 0.0 else color.darkened(-shift)
