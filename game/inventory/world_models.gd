class_name WorldModels
extends RefCounted
## Helpers for showing items in the world: measuring models and the bundle
## of notes that stands for money.

static var _note: StandardMaterial3D = null


## Combined bounds of every mesh under a node, in the node's own space.
static func bounds_of(root: Node3D) -> AABB:
	var box := AABB()
	var first := true
	for node in root.find_children("*", "MeshInstance3D", true, false):
		var mesh := node as MeshInstance3D
		if mesh.mesh == null:
			continue
		var place := Transform3D.IDENTITY
		var walker: Node = mesh
		while walker != root and walker is Node3D:
			place = (walker as Node3D).transform * place
			walker = walker.get_parent()
		var part := place * mesh.get_aabb()
		box = part if first else box.merge(part)
		first = false
	return box


static func cash(amount: int) -> Node3D:
	if _note == null:
		_note = StandardMaterial3D.new()
		_note.albedo_color = Color(0.5, 0.62, 0.5)
		_note.roughness = 0.85
	var root := Node3D.new()
	for index in clampi(amount / 40 + 1, 1, 5):
		var wad := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(0.15, 0.018, 0.07)
		box.material = _note
		wad.mesh = box
		wad.position = Vector3(randf_range(-0.03, 0.03), 0.012 + 0.019 * index, 0.0)
		wad.rotation.y = randf_range(-0.5, 0.5)
		root.add_child(wad)
	return root
