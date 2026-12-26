class_name CharacterFactory
extends RefCounted
## STUB (owner: Characters). Builds people from profiles.


static func create(profile: CharacterProfile) -> CharacterRig:
	var rig := CharacterRig.new()
	rig.profile = profile
	var body := MeshInstance3D.new()
	var capsule := CapsuleMesh.new()
	capsule.radius = 0.3
	capsule.height = 1.8 * profile.height
	var material := StandardMaterial3D.new()
	material.albedo_color = Color.from_hsv(fposmod(profile.face_seed * 0.137, 1.0), 0.5, 0.8)
	capsule.material = material
	body.mesh = capsule
	body.position.y = capsule.height * 0.5
	rig.add_child(body)
	return rig


## Random plausible adult for a role and region wealth (0..1).
static func random_profile(
	random: RandomNumberGenerator, role: StringName = &"civilian", _wealth: float = 0.5
) -> CharacterProfile:
	var profile := CharacterProfile.new()
	profile.face_seed = random.randi()
	profile.body = &"female" if random.randf() < 0.5 else &"male"
	profile.role = role
	return profile


## Named story characters: always look the same. Ids live in missions/cast.gd.
static func named_profile(id: StringName) -> CharacterProfile:
	var random := RandomNumberGenerator.new()
	random.seed = hash(id)
	return random_profile(random)
