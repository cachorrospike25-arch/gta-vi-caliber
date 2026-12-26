class_name RigGrip
extends RefCounted
## Where a held object sits in the palm. Objects are modelled with -Z forward,
## +Y up and the origin at the grip.


static func transform_of(bone: String) -> Transform3D:
	# Hand bones: Y along the fingers, Z out of the back of the hand.
	var mirror := -1.0 if bone.ends_with("L") else 1.0
	var forward := Vector3(0.0, 1.0, 0.0)
	var up := Vector3(mirror, 0.0, 0.0)
	var basis := Basis.looking_at(forward, up)
	return Transform3D(basis, Vector3(0.0, 0.075, -0.03))
