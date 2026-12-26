class_name ShapeKit
extends RefCounted
## Solid building blocks written into a MeshBatch. Texture coordinates are
## metres: u runs to the viewer's right, v runs up (or up the slope), which is
## the tangent frame the world shaders assume.
##
## Frames: x right, y up, z toward the viewer (outward, `facing`). Boxes stand
## on their origin (base centre).

const FRONT: int = 1
const RIGHT: int = 2
const BACK: int = 4
const LEFT: int = 8
const TOP: int = 16
const BOTTOM: int = 32
const SIDES: int = FRONT | RIGHT | BACK | LEFT
const ALL: int = SIDES | TOP | BOTTOM
const NO_BOTTOM: int = SIDES | TOP


## Frame with z along `facing` (horizontal unit vector) and x to its right.
static func frame(origin: Vector3, facing: Vector3) -> Transform3D:
	return Transform3D(Basis(Vector3.UP.cross(facing), Vector3.UP, facing), origin)


static func frame_yaw(origin: Vector3, yaw: float) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, yaw), origin)


static func box(batch: MeshBatch, xf: Transform3D, size: Vector3, faces: int = NO_BOTTOM) -> void:
	var x := xf.basis.x * (size.x * 0.5)
	var y := xf.basis.y * size.y
	var z := xf.basis.z * (size.z * 0.5)
	var o := xf.origin
	var p000 := o - x - z
	var p100 := o + x - z
	var p001 := o - x + z
	var p101 := o + x + z
	var p010 := p000 + y
	var p110 := p100 + y
	var p011 := p001 + y
	var p111 := p101 + y
	var w := size.x
	var h := size.y
	var d := size.z
	if faces & FRONT:
		_face(batch, p001, p101, p111, p011, xf.basis.z, 0.0, w, h)
	if faces & RIGHT:
		_face(batch, p101, p100, p110, p111, xf.basis.x, w, d, h)
	if faces & BACK:
		_face(batch, p100, p000, p010, p110, -xf.basis.z, w + d, w, h)
	if faces & LEFT:
		_face(batch, p000, p001, p011, p010, -xf.basis.x, w * 2.0 + d, d, h)
	if faces & TOP:
		_face(batch, p011, p111, p110, p010, xf.basis.y, 0.0, w, d)
	if faces & BOTTOM:
		_face(batch, p000, p100, p101, p001, -xf.basis.y, 0.0, w, d)


## Box given by centre and size along the frame axes.
static func block(
	batch: MeshBatch, xf: Transform3D, center: Vector3, size: Vector3, faces: int = NO_BOTTOM
) -> void:
	var base := center - Vector3(0.0, size.y * 0.5, 0.0)
	box(batch, Transform3D(xf.basis, xf * base), size, faces)


## Box between two points in the frame (min and max corners).
static func span(
	batch: MeshBatch, xf: Transform3D, low: Vector3, high: Vector3, faces: int = NO_BOTTOM
) -> void:
	var base := Vector3((low.x + high.x) * 0.5, low.y, (low.z + high.z) * 0.5)
	box(batch, Transform3D(xf.basis, xf * base), high - low, faces)


## Vertical wall panel facing +z of the frame, from (x0, y0) to (x1, y1).
static func panel(
	batch: MeshBatch, xf: Transform3D, x0: float, x1: float, y0: float, y1: float, z: float = 0.0
) -> void:
	var a := xf * Vector3(x0, y0, z)
	var b := xf * Vector3(x1, y0, z)
	var c := xf * Vector3(x1, y1, z)
	var d := xf * Vector3(x0, y1, z)
	batch.quad_n(
		a, b, c, d, xf.basis.z, Vector2(x0, y0), Vector2(x1, y0), Vector2(x1, y1), Vector2(x0, y1)
	)


## Horizontal rectangle facing up, x0..x1 by z0..z1 at height y.
static func floor_rect(
	batch: MeshBatch, xf: Transform3D, x0: float, x1: float, z0: float, z1: float, y: float
) -> void:
	batch.quad_n(
		xf * Vector3(x0, y, z1),
		xf * Vector3(x1, y, z1),
		xf * Vector3(x1, y, z0),
		xf * Vector3(x0, y, z0),
		xf.basis.y,
		Vector2(x0, -z1),
		Vector2(x1, -z1),
		Vector2(x1, -z0),
		Vector2(x0, -z0)
	)


## Horizontal rectangle facing down (ceilings, soffits).
static func ceiling_rect(
	batch: MeshBatch, xf: Transform3D, x0: float, x1: float, z0: float, z1: float, y: float
) -> void:
	batch.quad_n(
		xf * Vector3(x0, y, z0),
		xf * Vector3(x1, y, z0),
		xf * Vector3(x1, y, z1),
		xf * Vector3(x0, y, z1),
		-xf.basis.y,
		Vector2(x0, z0),
		Vector2(x1, z0),
		Vector2(x1, z1),
		Vector2(x0, z1)
	)


## Rectangular bar between two world points. `up` orients the cross-section.
static func beam(
	batch: MeshBatch,
	from: Vector3,
	to: Vector3,
	width: float,
	height: float,
	up: Vector3 = Vector3.UP,
	caps: bool = true
) -> void:
	var along := to - from
	var length := along.length()
	if length < 0.001:
		return
	along /= length
	if absf(along.dot(up)) > 0.98:
		up = Vector3.RIGHT if absf(along.x) < 0.9 else Vector3.BACK
	var side := along.cross(up).normalized()
	var top := side.cross(along)
	var s := side * (width * 0.5)
	var t := top * (height * 0.5)
	# Side faces run from `from` to `to`; u is the length.
	_face(batch, from + s - t, to + s - t, to + s + t, from + s + t, side, 0.0, length, height)
	_face(batch, to - s - t, from - s - t, from - s + t, to - s + t, -side, 0.0, length, height)
	_face(batch, from + s + t, to + s + t, to - s + t, from - s + t, top, 0.0, length, width)
	_face(batch, from - s - t, to - s - t, to + s - t, from + s - t, -top, 0.0, length, width)
	if caps:
		_face(
			batch, to + s - t, to - s - t, to - s + t, to + s + t, along, 0.0, width, height
		)
		_face(
			batch,
			from - s - t,
			from + s - t,
			from + s + t,
			from - s + t,
			-along,
			0.0,
			width,
			height
		)


## Upright cylinder or cone frustum standing on the frame origin.
static func cylinder(
	batch: MeshBatch,
	xf: Transform3D,
	radius_low: float,
	radius_high: float,
	height: float,
	sides: int = 10,
	cap: bool = true
) -> void:
	var step := TAU / sides
	var arc := step * maxf(radius_low, radius_high)
	var slope := (radius_low - radius_high) / maxf(height, 0.001)
	for i in sides:
		var a0 := -step * i
		var a1 := -step * (i + 1)
		var d0 := Vector3(cos(a0), 0.0, sin(a0))
		var d1 := Vector3(cos(a1), 0.0, sin(a1))
		var n0 := xf.basis * Vector3(d0.x, slope, d0.z).normalized()
		var n1 := xf.basis * Vector3(d1.x, slope, d1.z).normalized()
		var top := Vector3(0.0, height, 0.0)
		batch.vertices.append(xf * (d0 * radius_low))
		batch.vertices.append(xf * (d1 * radius_low))
		batch.vertices.append(xf * (d1 * radius_high + top))
		batch.vertices.append(xf * (d0 * radius_high + top))
		batch.normals.append(n0)
		batch.normals.append(n1)
		batch.normals.append(n1)
		batch.normals.append(n0)
		batch.uvs.append(Vector2(arc * i, 0.0))
		batch.uvs.append(Vector2(arc * (i + 1), 0.0))
		batch.uvs.append(Vector2(arc * (i + 1), height))
		batch.uvs.append(Vector2(arc * i, height))
		batch._finish_quad()
	if cap and radius_high > 0.01:
		disc(batch, xf.translated_local(Vector3(0.0, height, 0.0)), radius_high, sides)


## Flat disc facing the frame's +y, made of quads around the centre.
static func disc(batch: MeshBatch, xf: Transform3D, radius: float, sides: int = 10) -> void:
	var step := TAU / sides
	var i := 0
	while i < sides:
		var p := [
			Vector2.ZERO,
			Vector2.from_angle(-step * i) * radius,
			Vector2.from_angle(-step * (i + 1)) * radius,
			Vector2.from_angle(-step * mini(i + 2, sides)) * radius
		]
		batch.quad_n(
			xf.origin,
			xf * Vector3(p[1].x, 0.0, p[1].y),
			xf * Vector3(p[2].x, 0.0, p[2].y),
			xf * Vector3(p[3].x, 0.0, p[3].y),
			xf.basis.y,
			p[0],
			p[1],
			p[2],
			p[3]
		)
		i += 2


## Surface of revolution. profile: (radius, height) pairs from bottom to top.
static func lathe(
	batch: MeshBatch, xf: Transform3D, profile: PackedVector2Array, sides: int = 12
) -> void:
	var step := TAU / sides
	var run := 0.0
	for k in profile.size() - 1:
		var low := profile[k]
		var high := profile[k + 1]
		var length := low.distance_to(high)
		if length < 0.0001:
			continue
		var tilt := Vector2(high.y - low.y, low.x - high.x) / length
		var arc := step * maxf(low.x, high.x)
		for i in sides:
			var a0 := -step * i
			var a1 := -step * (i + 1)
			var d0 := Vector3(cos(a0), 0.0, sin(a0))
			var d1 := Vector3(cos(a1), 0.0, sin(a1))
			var up := Vector3.UP * tilt.y
			var n0 := (xf.basis * (d0 * tilt.x + up)).normalized()
			var n1 := (xf.basis * (d1 * tilt.x + up)).normalized()
			batch.vertices.append(xf * (d0 * low.x + Vector3.UP * low.y))
			batch.vertices.append(xf * (d1 * low.x + Vector3.UP * low.y))
			batch.vertices.append(xf * (d1 * high.x + Vector3.UP * high.y))
			batch.vertices.append(xf * (d0 * high.x + Vector3.UP * high.y))
			batch.normals.append(n0)
			batch.normals.append(n1)
			batch.normals.append(n1)
			batch.normals.append(n0)
			batch.uvs.append(Vector2(arc * i, run))
			batch.uvs.append(Vector2(arc * (i + 1), run))
			batch.uvs.append(Vector2(arc * (i + 1), run + length))
			batch.uvs.append(Vector2(arc * i, run + length))
			batch._finish_quad()
		run += length


## Round bar along a polyline (pipes, cables, handrails).
static func tube(
	batch: MeshBatch, points: PackedVector3Array, radius: float, sides: int = 6
) -> void:
	for k in points.size() - 1:
		var along := points[k + 1] - points[k]
		var length := along.length()
		if length < 0.001:
			continue
		var up := along / length
		var guide := Vector3.RIGHT if absf(up.x) < 0.9 else Vector3.BACK
		var x := guide.cross(up).normalized()
		var z := x.cross(up)
		cylinder(
			batch, Transform3D(Basis(x, up, z), points[k]), radius, radius, length, sides, false
		)


## Convex polygon (XZ of the frame) facing up at height y.
static func polygon(batch: MeshBatch, xf: Transform3D, points: PackedVector2Array, y: float) -> void:
	# Points run clockwise seen from above in x/z, i.e. counter-clockwise for
	# a viewer looking down with z toward them.
	var i := 1
	while i < points.size() - 1:
		var p0 := points[0]
		var p1 := points[i]
		var p2 := points[i + 1]
		var p3 := points[mini(i + 2, points.size() - 1)]
		batch.quad_n(
			xf * Vector3(p0.x, y, p0.y),
			xf * Vector3(p1.x, y, p1.y),
			xf * Vector3(p2.x, y, p2.y),
			xf * Vector3(p3.x, y, p3.y),
			xf.basis.y,
			Vector2(p0.x, -p0.y),
			Vector2(p1.x, -p1.y),
			Vector2(p2.x, -p2.y),
			Vector2(p3.x, -p3.y)
		)
		i += 2


## Steps climbing toward -z (into the building). Origin: front bottom centre.
static func stairs(
	batch: MeshBatch, xf: Transform3D, width: float, rise: float, run: float, steps: int
) -> void:
	for i in steps:
		var low := Vector3(-width * 0.5, 0.0, -run * (i + 1))
		var high := Vector3(width * 0.5, rise * (i + 1), -run * i)
		span(batch, xf, low, high, FRONT | TOP | LEFT | RIGHT)


static func _face(
	batch: MeshBatch,
	a: Vector3,
	b: Vector3,
	c: Vector3,
	d: Vector3,
	normal: Vector3,
	u: float,
	width: float,
	height: float
) -> void:
	batch.quad_n(
		a,
		b,
		c,
		d,
		normal,
		Vector2(u, 0.0),
		Vector2(u + width, 0.0),
		Vector2(u + width, height),
		Vector2(u, height)
	)
