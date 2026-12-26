class_name PropKind
extends RefCounted
## One repeated object of the world: its meshes by distance and its body.

## Whole shape is visible from afar, so it comes with the wide ring of tiles.
var is_landmark: bool = false
## [Mesh, bands (Vector4: fade in from/to, fade out from/to), casts shadows]
var lods: Array = []
## Collision box standing on the origin; zero for things you walk through.
var solid: Vector3 = Vector3.ZERO
## Above zero the object is loose: cars send it flying (kg).
var mass: float = 0.0
## Shape shared by every loose object of this kind.
var shape: BoxShape3D
## Trees only: picture that stands in for the mesh far away, or -1.
var picture: int = -1
var picture_size: Vector2 = Vector2.ONE
var picture_tint: Color = Color.WHITE
var casts: bool = true


## Small things may skip the shadow maps from here on.
func shadowless() -> PropKind:
	casts = false
	return self


## Adds one level of detail made of a solid part and a leafy part.
func lod(
	solid_part: MeshBatch, leaf_part: MeshBatch, from: float, to: float, look: StringName = &"props"
) -> PropKind:
	var edge := 0.92
	var bands := Vector4(from * edge - 0.02, from - 0.01, to * edge, to)
	var mesh := ArrayMesh.new()
	if solid_part != null and not solid_part.is_empty():
		_add_surface(mesh, solid_part, look, bands)
	if leaf_part != null and not leaf_part.is_empty():
		_add_surface(mesh, leaf_part, &"billboard" if look == &"billboard" else &"foliage", bands)
	lods.append([mesh, bands, look != &"billboard" and casts])
	return self


func body(size: Vector3, weight: float = 0.0) -> PropKind:
	solid = size
	mass = weight
	if weight > 0.0:
		shape = BoxShape3D.new()
		shape.size = size
	return self


func _add_surface(mesh: ArrayMesh, part: MeshBatch, look: StringName, bands: Vector4) -> void:
	mesh.add_surface_from_arrays(
		Mesh.PRIMITIVE_TRIANGLES, part.to_arrays(), [], {}, MeshBatch.FORMAT
	)
	mesh.surface_set_material(mesh.get_surface_count() - 1, WorldMaterials.ranged(look, bands))
