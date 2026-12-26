class_name CharacterFactory
extends RefCounted
## Builds people from profiles.


static func create(profile: CharacterProfile) -> CharacterRig:
	var rig := CharacterRig.new()
	rig.name = "Rig"
	rig.apply_profile(profile)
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


## Named story characters: always look the same.
static func named_profile(id: StringName) -> CharacterProfile:
	return CastLooks.profile(id)
