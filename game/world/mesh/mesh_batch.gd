class_name MeshBatch
extends RefCounted
## Collects quads for one draw call. Every quad has its own four vertices, so
## the index buffer is a fixed pattern and appending stays cheap in GDScript.
## Each worker job owns its batches; nothing here touches the scene.
##
## Corner order is counter-clockwise seen from the front (a, b, c, d). The
## "pen" fields (color, code_*) apply to everything added after they are set.

const FORMAT: int = Mesh.ARRAY_CUSTOM_RGBA8_UNORM << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT

static var _pattern: PackedInt32Array = PackedInt32Array()
static var _pattern_mutex: Mutex = Mutex.new()

var vertices: PackedVector3Array = PackedVector3Array()
var normals: PackedVector3Array = PackedVector3Array()
var uvs: PackedVector2Array = PackedVector2Array()
var uvs2: PackedVector2Array = PackedVector2Array()
var colors: PackedColorArray = PackedColorArray()
var custom: PackedByteArray = PackedByteArray()

## Tint; alpha is ambient occlusion (1 = open).
var color: Color = Color.WHITE
## Four free bytes, meaning depends on the shader of the batch.
var code_a: int = 0
var code_b: int = 0
var code_c: int = 0
var code_d: int = 0
## Constant second UV, written only when `with_uv2` is on.
var uv2: Vector2 = Vector2.ZERO
var with_uv2: bool = false


func _init(use_uv2: bool = false) -> void:
	with_uv2 = use_uv2


func is_empty() -> bool:
	return vertices.is_empty()


func quad_count() -> int:
	return vertices.size() >> 2


## Sets the four code bytes at once.
func pen(new_color: Color, a: int = 0, b: int = 0, c: int = 0, d: int = 0) -> void:
	color = new_color
	code_a = a
	code_b = b
	code_c = c
	code_d = d


## Quad with explicit texture coordinates at each corner.
func quad(
	a: Vector3,
	b: Vector3,
	c: Vector3,
	d: Vector3,
	ta: Vector2,
	tb: Vector2,
	tc: Vector2,
	td: Vector2
) -> void:
	var normal := (b - a).cross(d - a)
	if normal.length_squared() < 1e-9:
		normal = (c - b).cross(d - c)
	quad_n(a, b, c, d, normal.normalized(), ta, tb, tc, td)


func quad_n(
	a: Vector3,
	b: Vector3,
	c: Vector3,
	d: Vector3,
	normal: Vector3,
	ta: Vector2,
	tb: Vector2,
	tc: Vector2,
	td: Vector2
) -> void:
	vertices.append(a)
	vertices.append(b)
	vertices.append(c)
	vertices.append(d)
	normals.append(normal)
	normals.append(normal)
	normals.append(normal)
	normals.append(normal)
	uvs.append(ta)
	uvs.append(tb)
	uvs.append(tc)
	uvs.append(td)
	_finish_quad()


## Rectangle whose texture starts at (u, v) and runs in metres.
func rect(a: Vector3, b: Vector3, c: Vector3, d: Vector3, u: float = 0.0, v: float = 0.0) -> void:
	var width := a.distance_to(b)
	var height := a.distance_to(d)
	quad(
		a,
		b,
		c,
		d,
		Vector2(u, v),
		Vector2(u + width, v),
		Vector2(u + width, v + height),
		Vector2(u, v + height)
	)


## Changes the ambient occlusion of the last quad: bottom (a, b), top (c, d).
func shade_last(bottom: float, top: float) -> void:
	var at := colors.size() - 4
	var tone := colors[at]
	tone.a = bottom
	colors[at] = tone
	colors[at + 1] = tone
	tone.a = top
	colors[at + 2] = tone
	colors[at + 3] = tone


## Quad with one normal per corner (smooth shading on round shapes).
func quad_smooth(corners: Array[Vector3], corner_normals: Array[Vector3], uv: Rect2) -> void:
	for i in 4:
		vertices.append(corners[i])
		normals.append(corner_normals[i])
	uvs.append(uv.position)
	uvs.append(Vector2(uv.end.x, uv.position.y))
	uvs.append(uv.end)
	uvs.append(Vector2(uv.position.x, uv.end.y))
	_finish_quad()


func triangle(a: Vector3, b: Vector3, c: Vector3, ta: Vector2, tb: Vector2, tc: Vector2) -> void:
	quad_n(a, b, c, c, (b - a).cross(c - a).normalized(), ta, tb, tc, tc)


## Copies another batch, moved by `xf`. tint multiplies its colours.
func stamp(source: MeshBatch, xf: Transform3D, tint: Color = Color.WHITE) -> void:
	vertices.append_array(xf * source.vertices)
	normals.append_array(Transform3D(xf.basis.orthonormalized(), Vector3.ZERO) * source.normals)
	uvs.append_array(source.uvs)
	if with_uv2:
		if source.with_uv2:
			uvs2.append_array(source.uvs2)
		else:
			var filler := PackedVector2Array()
			filler.resize(source.vertices.size())
			filler.fill(uv2)
			uvs2.append_array(filler)
	if tint == Color.WHITE:
		colors.append_array(source.colors)
	else:
		for value in source.colors:
			colors.append(value * tint)
	custom.append_array(source.custom)


## Surface arrays for ArrayMesh.add_surface_from_arrays with FORMAT.
func to_arrays() -> Array:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	if with_uv2:
		arrays[Mesh.ARRAY_TEX_UV2] = uvs2
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_CUSTOM0] = custom
	arrays[Mesh.ARRAY_INDEX] = quad_indices(quad_count())
	return arrays


## Cuts the batch into surfaces small enough to upload without a hitch.
func to_chunks(max_quads: int) -> Array[Array]:
	var result: Array[Array] = []
	var total := quad_count()
	if total == 0:
		return result
	if total <= max_quads:
		result.append(to_arrays())
		return result
	var start := 0
	while start < total:
		var count := mini(max_quads, total - start)
		var from := start * 4
		var to := (start + count) * 4
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = vertices.slice(from, to)
		arrays[Mesh.ARRAY_NORMAL] = normals.slice(from, to)
		arrays[Mesh.ARRAY_TEX_UV] = uvs.slice(from, to)
		if with_uv2:
			arrays[Mesh.ARRAY_TEX_UV2] = uvs2.slice(from, to)
		arrays[Mesh.ARRAY_COLOR] = colors.slice(from, to)
		arrays[Mesh.ARRAY_CUSTOM0] = custom.slice(from * 4, to * 4)
		arrays[Mesh.ARRAY_INDEX] = quad_indices(count)
		result.append(arrays)
		start += count
	return result


## Convenience for shared props built once at load time (main thread).
func to_mesh(material: Material) -> ArrayMesh:
	var mesh := ArrayMesh.new()
	if not is_empty():
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, to_arrays(), [], {}, FORMAT)
		mesh.surface_set_material(0, material)
	return mesh


static func quad_indices(count: int) -> PackedInt32Array:
	_pattern_mutex.lock()
	var have := _pattern.size() / 6
	if have < count:
		var want := maxi(count, maxi(have * 2, 4096))
		for i in range(have, want):
			var base := i * 4
			_pattern.append(base)
			_pattern.append(base + 2)
			_pattern.append(base + 1)
			_pattern.append(base)
			_pattern.append(base + 3)
			_pattern.append(base + 2)
	var result := _pattern.slice(0, count * 6)
	_pattern_mutex.unlock()
	return result


func _finish_quad() -> void:
	colors.append(color)
	colors.append(color)
	colors.append(color)
	colors.append(color)
	for _i in 4:
		custom.append(code_a)
		custom.append(code_b)
		custom.append(code_c)
		custom.append(code_d)
	if with_uv2:
		uvs2.append(uv2)
		uvs2.append(uv2)
		uvs2.append(uv2)
		uvs2.append(uv2)
