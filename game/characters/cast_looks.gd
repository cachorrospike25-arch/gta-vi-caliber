class_name CastLooks
extends RefCounted
## Hand-tuned looks of the named characters (docs/GDD.md).

## id -> everything that differs from a random person of that body. "wear"
## lists garments with an optional colour, "hair" is style and shade.
const LOOKS: Dictionary = {
	&"joana":
	{
		"body": &"female",
		"height": 1.03,
		"weight": 0.4,
		"muscle": 0.6,
		"age": 0.32,
		"skin": Color(0.6, 0.42, 0.3),
		"hair": [&"curly_long", &"dark_brown"],
		"wear":
		[[&"camisa_manga_longa", Color(0.84, 0.83, 0.79)], [&"calca_trabalho"], [&"tenis_preto"]],
		"face": {&"african": 0.42, &"asian": 0.14, &"caucasian": 0.44, &"jaw_width": 0.1},
	},
	&"taina":
	{
		"body": &"female",
		"height": 0.98,
		"weight": 0.45,
		"muscle": 0.7,
		"age": 0.24,
		"skin": Color(0.5, 0.33, 0.22),
		"hair": [&"ponytail", &"black"],
		"wear": [[&"camisa_oficina"], [&"calca_trabalho"], [&"tenis_preto"]],
		"face": {&"african": 0.2, &"asian": 0.5, &"caucasian": 0.3, &"cheekbones": 0.5},
	},
	&"celeste":
	{
		"body": &"female",
		"height": 0.95,
		"weight": 0.68,
		"muscle": 0.4,
		"age": 0.82,
		"skin": Color(0.25, 0.155, 0.105),
		"hair": [&"bun", &"grey"],
		"wear": [[&"camisa_florida", Color(0.42, 0.12, 0.09)], [&"calca_sarja"], [&"tenis_lona"]],
		"face": {&"african": 0.9, &"asian": 0.0, &"caucasian": 0.1, &"lips_full": 0.3},
	},
	&"otavio":
	{
		"body": &"male",
		"height": 1.05,
		"weight": 0.52,
		"muscle": 0.45,
		"age": 0.68,
		"skin": Color(0.84, 0.66, 0.55),
		"hair": [&"slick_back", &"grey"],
		"wear":
		[[&"camisa_manga_longa", Color(0.1, 0.11, 0.13)], [&"calca_social"], [&"tenis_preto"]],
		"face":
		{&"african": 0.0, &"asian": 0.0, &"caucasian": 1.0, &"nose_hump": 0.4, &"cheeks": -0.4},
	},
	&"livia":
	{
		"body": &"female",
		"height": 1.05,
		"weight": 0.42,
		"muscle": 0.65,
		"age": 0.45,
		"role": &"police",
		"skin": Color(0.72, 0.52, 0.39),
		"hair": [&"bob", &"dark_brown"],
		"wear": [[&"farda_guarda"], [&"calca_farda"], [&"tenis_preto"]],
		"face": {&"african": 0.1, &"asian": 0.15, &"caucasian": 0.75, &"brow_height": -0.3},
	},
	&"zeca":
	{
		"body": &"male",
		"height": 0.97,
		"weight": 0.6,
		"muscle": 0.6,
		"age": 0.78,
		"beard": &"full",
		"skin": Color(0.44, 0.28, 0.18),
		"hair": [&"receding", &"white"],
		"wear": [[&"camiseta_cardume"], [&"bermuda_sarja"], [&"tenis_lona"]],
		"face": {&"african": 0.5, &"asian": 0.2, &"caucasian": 0.3, &"nose_width": 0.4},
	},
	&"anselmo":
	{
		"body": &"male",
		"height": 1.0,
		"weight": 0.4,
		"muscle": 0.25,
		"age": 0.88,
		"beard": &"long",
		"skin": Color(0.36, 0.23, 0.155),
		"hair": [&"short_afro", &"white"],
		"wear": [[&"sueter_leve"], [&"calca_sarja"], [&"tenis_lona"]],
		"face": {&"african": 0.85, &"asian": 0.0, &"caucasian": 0.15},
	},
	&"nadia":
	{
		"body": &"female",
		"height": 1.0,
		"weight": 0.36,
		"muscle": 0.4,
		"age": 0.28,
		"skin": Color(0.78, 0.58, 0.45),
		"hair": [&"wavy", &"red"],
		"wear": [[&"camisa_imprensa"], [&"jeans_reto"], [&"tenis_coral"]],
		"face": {&"african": 0.1, &"asian": 0.1, &"caucasian": 0.8, &"eye_size": 0.25},
	},
	&"caetano":
	{
		"body": &"male",
		"height": 1.07,
		"weight": 0.66,
		"muscle": 0.85,
		"age": 0.5,
		"beard": &"goatee",
		"skin": Color(0.58, 0.38, 0.26),
		"hair": [&"locs", &"dark_brown"],
		"wear": [[&"regata_lisa", Color(0.05, 0.055, 0.06)], [&"jeans_preto"], [&"tenis_preto"]],
		"face":
		{&"african": 0.6, &"asian": 0.0, &"caucasian": 0.4, &"brow_ridge": 0.5, &"jaw_width": 0.5},
	},
}


static func profile(id: StringName) -> CharacterProfile:
	if LOOKS.has(id):
		return _from_look(id, LOOKS[id])
	var result := CharacterProfile.new()
	result.body = &"male"
	result.height = 1.035
	result.weight = 0.42
	result.muscle = 0.72
	result.age = 0.2
	result.face_seed = hash(id)
	result.face = {
		&"african": 0.42,
		&"asian": 0.14,
		&"caucasian": 0.44,
		&"nose_width": -0.1,
		&"nose_length": 0.05,
		&"nose_hump": 0.15,
		&"nose_tip": 0.1,
		&"nose_size": -0.1,
		&"nose_bridge": 0.2,
		&"lips_full": 0.1,
		&"mouth_width": 0.15,
		&"mouth_corners": 0.1,
		&"jaw_width": 0.35,
		&"chin_length": 0.12,
		&"chin_forward": 0.2,
		&"cheekbones": 0.4,
		&"cheeks": -0.25,
		&"eye_size": 0.05,
		&"eye_tilt": 0.15,
		&"eye_space": 0.0,
		&"eye_fold": -0.1,
		&"brow_height": -0.2,
		&"brow_ridge": 0.25,
		&"forehead": 0.0,
		&"face_width": -0.1,
		&"face_long": 0.15,
		&"face_square": 0.2,
		&"ears": -0.1,
		&"neck_width": 0.25,
	}
	result.skin_tone = Color(0.6, 0.42, 0.3)
	result.eye_color = Color(0.17, 0.09, 0.04)
	result.hair_style = &"curly"
	result.hair_color = Color(0.075, 0.05, 0.035)
	result.facial_hair = &"stubble"
	result.outfit = {
		&"top": Wardrobe.wear(&"camiseta_lisa", Color(0.1, 0.27, 0.33)),
		&"bottom": Wardrobe.wear(&"jeans_reto"),
		&"shoes": Wardrobe.wear(&"tenis_lona"),
	}
	return result


static func _from_look(id: StringName, look: Dictionary) -> CharacterProfile:
	var result := CharacterProfile.new()
	for key: String in ["body", "height", "weight", "muscle", "age"]:
		result.set(key, look[key])
	result.role = look.get("role", &"civilian")
	result.face_seed = hash(id)
	result.face = (look["face"] as Dictionary).duplicate()
	result.skin_tone = look["skin"]
	result.hair_style = look["hair"][0]
	result.hair_color = Wardrobe.hair_colors()[look["hair"][1]]["color"]
	result.facial_hair = look.get("beard", &"none")
	for item: Array in look["wear"]:
		var slot: StringName = Wardrobe.garment(item[0])["slot"]
		result.outfit[slot] = Wardrobe.wear(item[0])
		if item.size() > 1:
			result.outfit[slot]["color"] = item[1]
	return result
