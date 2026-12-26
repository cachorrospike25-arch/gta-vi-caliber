class_name CharacterLook
extends RefCounted
## Works out what a person consists of: which meshes, materials and colours.
## Pure data; CharacterRig turns it into nodes.

## One visible piece. `key` is a mesh key without its level suffix.
class Part:
	var key: String
	var material: Material
	## Surface materials of the head (skin, eyes, lashes) instead of one.
	var surfaces: Array[Material] = []
	var uniforms: Dictionary = {}
	## &"body" is skinned, &"hair", &"hat" and &"glasses" ride on the head.
	var mount: StringName = &"body"
	var shaped := true

	func _init(mesh_key: String, mesh_material: Material = null) -> void:
		key = mesh_key
		material = mesh_material


const LINING := Color(0.13, 0.14, 0.17)
## Hats that press the hair down: hidden parts of tall styles.
const FLAT_UNDER_HAT: Dictionary = {
	&"afro": &"short_afro",
	&"curly_long": &"wavy",
	&"curly": &"short",
	&"fade": &"buzz",
	&"bun": &"ponytail",
	&"man_bun": &"ponytail",
	&"short": &"receding",
	&"side_part": &"receding",
	&"slick_back": &"receding",
	&"locs": &"braids",
}
const SCALP_SHARE: Dictionary = {&"bald": 0.0, &"receding": 0.55, &"cornrows": 0.55, &"buzz": 0.95}

var parts: Array[Part] = []
## Height that the soles add under the bare feet, unscaled metres.
var sole := 0.0
var shapes: Dictionary = {}
var upper: StringName = &"torso"
var lower: StringName = &"legs"


static func of(profile: CharacterProfile) -> CharacterLook:
	var look := CharacterLook.new()
	look.shapes = FaceMaker.weights(profile)
	look._add_clothes(profile)
	look._add_skin(profile)
	look._add_hair(profile)
	return look


func _add_skin(profile: CharacterProfile) -> void:
	var random := RandomNumberGenerator.new()
	random.seed = hash([profile.face_seed, "skin"])
	var body := profile.body
	var tone := profile.skin_tone
	var linear := tone.srgb_to_linear()
	var light := linear.get_luminance()
	var state := Vector4(
		clampf((profile.age - 0.15) * 1.25, 0.0, 1.0),
		random.randf_range(0.25, 0.8) * (0.6 + 0.4 * smoothstep(0.1, 0.5, light)),
		maxf(random.randfn(-0.2, 0.45), 0.0) * smoothstep(0.12, 0.4, light),
		0.0
	)
	var lips := Color(tone.r * 0.86, tone.g * 0.6, tone.b * 0.62)
	var lip_strength := random.randf_range(0.3, 0.55)
	if body == &"female":
		var makeup: Array[Color] = [
			Color(0.6, 0.2, 0.22), Color(0.52, 0.16, 0.2), Color(0.66, 0.33, 0.3), Color(0.45, 0.14, 0.14)
		]
		lips = tone.lerp(makeup[random.randi() % makeup.size()], random.randf_range(0.35, 0.85))
		lip_strength = random.randf_range(0.45, 0.85)
	lips.a = lip_strength
	var hair := profile.hair_color
	var scalp: float = SCALP_SHARE.get(profile.hair_style, 0.82)
	var stubble := 0.0
	if body == &"male":
		stubble = {&"none": random.randf_range(0.0, 0.16), &"stubble": 0.62}.get(profile.facial_hair, 0.72)
	var common := {&"skin_tone": tone, &"skin_state": state, &"underwear": LINING}
	var head := Part.new("%s/head" % body)
	head.surfaces = [
		CharacterParts.material(&"head"), CharacterParts.material(&"eyes"), CharacterParts.material(&"lashes")
	]
	head.uniforms = common.duplicate()
	head.uniforms[&"lip_color"] = lips
	head.uniforms[&"hair_tint"] = Color(hair.r, hair.g, hair.b, scalp)
	var tuck := 0.0 if upper == &"torso" else 1.0
	head.uniforms[&"face_hair"] = Vector4(0.95 if body == &"male" else 0.8, stubble, tuck, 0.0)
	head.uniforms[&"iris_color"] = profile.eye_color
	head.uniforms[&"gaze"] = Vector4(0.0, 0.0, 0.4, random.randf_range(0.05, 0.4))
	head.uniforms[&"lash_color"] = Color(0.02, 0.015, 0.012, 1.0 if body == &"female" else 0.65)
	parts.push_front(head)
	var pieces: Array[StringName] = [upper]
	if lower != &"none":
		pieces.append(lower)
	if not profile.outfit.has(&"shoes") or _shows_feet(profile):
		pieces.append(&"feet")
	for piece in pieces:
		var part := Part.new("%s/%s" % [body, piece], CharacterParts.material(&"body"))
		part.uniforms = common
		parts.append(part)


func _shows_feet(profile: CharacterProfile) -> bool:
	return _mesh_data(profile, &"shoes").get("skin", &"none") == &"feet"


static func _mesh_data(profile: CharacterProfile, slot: StringName) -> Dictionary:
	if not profile.outfit.has(slot):
		return {}
	var item := Wardrobe.garment(profile.outfit[slot].get("id", &""))
	return WardrobeData.MESHES.get(item.get("mesh", &""), {})


func _add_clothes(profile: CharacterProfile) -> void:
	upper = &"torso"
	lower = &"legs"
	var outer := _mesh_data(profile, &"outer")
	for slot: StringName in [&"bottom", &"top", &"outer", &"shoes", &"bag", &"hat", &"glasses"]:
		if not profile.outfit.has(slot):
			continue
		var entry: Dictionary = profile.outfit[slot]
		var item := Wardrobe.garment(entry.get("id", &""))
		if item.is_empty() or not Wardrobe.fits(entry["id"], profile.body):
			continue
		var data: Dictionary = WardrobeData.MESHES.get(item["mesh"], {})
		var rides := slot == &"hat" or slot == &"glasses"
		var key := String(item["mesh"]) if rides else "%s/%s" % [profile.body, item["mesh"]]
		var part := Part.new(key)
		part.material = CharacterParts.cloth_material(
			&"any" if rides else profile.body, item["mesh"], item.get("fabric", &"cotton")
		)
		part.uniforms = _colors(item, entry)
		if rides:
			part.mount = slot
			part.shaped = false
		match slot:
			&"top", &"outer":
				var shows: StringName = data.get("skin", &"arms")
				upper = _less_skin(upper, shows)
				if data.has("legs"):
					lower = data["legs"]
			&"bottom":
				lower = data.get("skin", &"none")
			&"shoes":
				sole = data.get("sole", 0.0)
		if slot == &"top" and not outer.is_empty():
			part.uniforms[&"layer"] = Vector4(1.0, 1.0 if outer.get("sleeves", true) else 0.0, 0.0, 0.0)
		parts.append(part)


## The piece that shows less of the arms and torso.
static func _less_skin(a: StringName, b: StringName) -> StringName:
	var order: Array[StringName] = [&"hands", &"forearms", &"arms", &"torso"]
	return a if order.find(a) <= order.find(b) else b


static func _colors(item: Dictionary, entry: Dictionary) -> Dictionary:
	var defaults: Array = item.get("colors", [Color.GRAY])
	var main: Color = entry.get("color", defaults[0])
	var trim: Color = defaults[1] if defaults.size() > 1 else main.darkened(0.12)
	var third: Color = defaults[2] if defaults.size() > 2 else main.lightened(0.5)
	return {
		&"color_a": main,
		&"color_b": entry.get("color_b", trim),
		&"color_c": entry.get("color_c", third),
		&"pattern":
		Vector4(
			entry.get("pattern", item.get("pattern", 0)),
			item.get("scale", 1.0),
			entry.get("print", item.get("print", 0)),
			entry.get("back_print", item.get("back_print", 0))
		),
	}


func _add_hair(profile: CharacterProfile) -> void:
	var style := profile.hair_style
	if profile.outfit.has(&"hat"):
		style = FLAT_UNDER_HAT.get(style, style)
	var color := profile.hair_color
	var grey := clampf((profile.age - 0.55) * 1.6, 0.0, 0.75)
	var uniforms := {
		&"hair_color": color.darkened(0.15),
		&"tip_color": color.lightened(0.12),
		&"hair_state": Vector4(grey, 0.0, 0.0, 1.0),
	}
	if style != &"bald" and HairFit.HOME.has(style):
		var part := Part.new(String(style), CharacterParts.material(&"hair"))
		part.uniforms = uniforms
		part.mount = &"hair"
		part.shaped = false
		parts.append(part)
	var beard := "beard_%s" % profile.facial_hair
	if profile.body == &"male" and CharacterParts.has_mesh(beard + "_0"):
		var part := Part.new(beard, CharacterParts.material(&"hair"))
		part.uniforms = uniforms
		part.mount = &"face"
		parts.append(part)
