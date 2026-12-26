class_name FaceMaker
extends RefCounted
## Turns a profile into blend shape weights. Faces are parametric: three
## ancestry shapes (their weights add up to 1) plus signed feature sliders
## where +-1 is the edge of what looks natural.

const RACES: Array[StringName] = [&"african", &"asian", &"caucasian"]
## Slider -> spread of the random value.
const FEATURES: Dictionary = {
	&"nose_width": 0.32,
	&"nose_length": 0.30,
	&"nose_hump": 0.30,
	&"nose_tip": 0.22,
	&"nose_size": 0.28,
	&"nose_bridge": 0.28,
	&"lips_full": 0.32,
	&"mouth_width": 0.30,
	&"mouth_corners": 0.24,
	&"jaw_width": 0.32,
	&"chin_length": 0.24,
	&"chin_forward": 0.24,
	&"cheekbones": 0.32,
	&"cheeks": 0.28,
	&"eye_size": 0.26,
	&"eye_tilt": 0.30,
	&"eye_space": 0.26,
	&"eye_fold": 0.34,
	&"brow_height": 0.28,
	&"brow_ridge": 0.28,
	&"forehead": 0.28,
	&"face_width": 0.28,
	&"face_long": 0.28,
	&"face_square": 0.28,
	&"ears": 0.34,
	&"neck_width": 0.24,
}
## Limits that keep extremes believable.
const LIMITS: Dictionary = {&"chin_length": 0.55, &"nose_tip": 0.5, &"nose_size": 0.6}


## All weights of the head: ancestry, features, age and build.
static func weights(profile: CharacterProfile) -> Dictionary:
	var result := {}
	var random := RandomNumberGenerator.new()
	random.seed = hash([profile.face_seed, "face"])
	_ancestry(result, profile, random)
	var softness := 0.8 if profile.body == &"female" else 1.0
	for feature: StringName in FEATURES:
		var limit: float = LIMITS.get(feature, 0.85)
		var value := clampf(random.randfn(0.0, FEATURES[feature]) * softness, -limit, limit)
		result[feature] = value
	for key: StringName in profile.face:
		result[key] = profile.face[key]
	result[&"old"] = clampf((profile.age - 0.28) * 1.3, 0.0, 1.0)
	result.merge(build(profile), true)
	return result


## Body shapes: how weight and muscle spread over the figure.
static func build(profile: CharacterProfile) -> Dictionary:
	var heavy := clampf((profile.weight - 0.5) * 2.0, 0.0, 1.0)
	var thin := clampf((0.5 - profile.weight) * 2.0, 0.0, 1.0)
	var random := RandomNumberGenerator.new()
	random.seed = hash([profile.face_seed, "build"])
	var belly := clampf(
		heavy * random.randf_range(0.35, 1.0) + maxf(profile.age - 0.5, 0.0) * 0.5, 0.0, 1.0
	)
	var result := {
		&"heavy": heavy * (0.95 if profile.body == &"female" else 0.85),
		&"thin": thin,
		&"muscular": clampf((profile.muscle - 0.45) * 1.7, 0.0, 1.0),
		&"belly": belly * (0.6 if profile.body == &"female" else 0.9),
	}
	if profile.body == &"female":
		result[&"hips"] = clampf(random.randfn(0.25, 0.3), -0.2, 0.9)
		result[&"bust"] = clampf(random.randfn(0.15, 0.3), -0.3, 0.8)
	else:
		result[&"slim_hips"] = clampf(random.randfn(0.2, 0.3), 0.0, 0.8)
	return result


## Ancestry follows the skin tone loosely, with plenty of mixing.
static func _ancestry(
	result: Dictionary, profile: CharacterProfile, random: RandomNumberGenerator
) -> void:
	var fixed := false
	for race in RACES:
		fixed = fixed or profile.face.has(race)
	if fixed:
		for race in RACES:
			result[race] = profile.face.get(race, 0.0)
		return
	var light := profile.skin_tone.srgb_to_linear().get_luminance()
	var dark := 1.0 - smoothstep(0.06, 0.42, light)
	var african := clampf(dark + random.randfn(0.0, 0.16), 0.02, 1.0)
	var asian := clampf(absf(random.randfn(0.0, 0.32)), 0.0, 0.9) * (1.0 - 0.5 * dark)
	var caucasian := clampf(1.05 - dark + random.randfn(0.0, 0.18), 0.03, 1.0)
	var total := african + asian + caucasian
	result[&"african"] = african / total
	result[&"asian"] = asian / total
	result[&"caucasian"] = caucasian / total
