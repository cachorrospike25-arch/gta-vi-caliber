class_name HeadFit
extends RefCounted
## Places rigid things (hair, hats, glasses) on a parametric head, using the
## measured fits in HairFit.


static func transform_of(
	part: CharacterLook.Part, profile: CharacterProfile, shapes: Dictionary
) -> Transform3D:
	var offset := Vector3.ZERO
	var size := Vector3.ONE
	var home: StringName = &"male"
	if part.mount == &"hair":
		home = HairFit.HOME.get(StringName(part.key), &"male")
	if home != profile.body:
		var other: Array = HairFit.OTHER_BODY[part.mount][home]
		offset = other[0]
		size = other[1]
	var table: Dictionary = HairFit.SHAPES[part.mount][profile.body]
	var extra := Vector3.ZERO
	var shift := Vector3.ZERO
	for shape: StringName in table:
		var weight: float = shapes.get(shape, 0.0)
		if weight == 0.0:
			continue
		shift += table[shape][0] * weight
		extra += table[shape][1] * weight
	var grow := Vector3.ONE + extra
	return Transform3D(Basis.from_scale(size * grow), offset * grow + shift)
