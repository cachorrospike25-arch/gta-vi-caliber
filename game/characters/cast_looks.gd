class_name CastLooks
extends RefCounted
## Hand-tuned looks of the named characters (docs/GDD.md).


static func profile(id: StringName) -> CharacterProfile:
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
