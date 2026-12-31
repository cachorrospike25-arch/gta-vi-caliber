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
	random: RandomNumberGenerator, role: StringName = &"civilian", wealth: float = 0.5
) -> CharacterProfile:
	return PeopleMaker.make(random, role, wealth)


## Named story characters: always look the same.
static func named_profile(id: StringName) -> CharacterProfile:
	return CastLooks.profile(id)
