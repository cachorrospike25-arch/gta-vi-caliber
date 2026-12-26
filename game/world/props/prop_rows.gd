class_name PropRows
extends RefCounted
## Instances of one prop on one tile, packed in the order MultiMesh.buffer
## wants: three rows of the transform, tint, custom data.

const FLOATS: int = 20

var rows: PackedVector4Array = PackedVector4Array()
## Lowest and highest foot of an instance.
var low: float = INF
var high: float = -INF


func add(xf: Transform3D, tint: Color, custom: Color) -> void:
	var b := xf.basis
	var o := xf.origin
	rows.append(Vector4(b.x.x, b.y.x, b.z.x, o.x))
	rows.append(Vector4(b.x.y, b.y.y, b.z.y, o.y))
	rows.append(Vector4(b.x.z, b.y.z, b.z.z, o.z))
	rows.append(Vector4(tint.r, tint.g, tint.b, tint.a))
	rows.append(Vector4(custom.r, custom.g, custom.b, custom.a))
	low = minf(low, o.y)
	high = maxf(high, o.y)


func count() -> int:
	@warning_ignore("integer_division")
	return rows.size() / 5


func buffer() -> PackedFloat32Array:
	return rows.to_byte_array().to_float32_array()


## Foot of one instance.
func place(index: int) -> Vector3:
	return Vector3(rows[index * 5].w, rows[index * 5 + 1].w, rows[index * 5 + 2].w)
