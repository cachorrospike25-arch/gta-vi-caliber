class_name RoofKit
extends RefCounted
## Pitched roofs. Frame origin: centre of the building at eave height.
## `size` is the wall footprint; roofs overhang it.


## Two slopes; the ridge runs along the frame's x. Returns the ridge height.
static func gable(
	batch: MeshBatch,
	xf: Transform3D,
	size: Vector2,
	pitch: float,
	overhang: float = 0.5,
	thickness: float = 0.14
) -> float:
	var half_w := size.x * 0.5 + overhang * 0.6
	var half_d := size.y * 0.5
	var rise := half_d * pitch
	var drop := overhang * pitch
	var edge := half_d + overhang
	for side: float in [1.0, -1.0]:
		var a := Vector3(-half_w * side, -drop, edge * side)
		var b := Vector3(half_w * side, -drop, edge * side)
		var c := Vector3(half_w * side, rise, 0.0)
		var d := Vector3(-half_w * side, rise, 0.0)
		_slope(batch, xf, a, b, c, d, thickness)
	return rise


## Triangular wall ends under a gable roof, facing +x and -x.
static func gable_walls(batch: MeshBatch, xf: Transform3D, size: Vector2, pitch: float) -> void:
	var half_w := size.x * 0.5
	var half_d := size.y * 0.5
	var rise := half_d * pitch
	for side: float in [1.0, -1.0]:
		var a := xf * Vector3(half_w * side, 0.0, half_d * side)
		var b := xf * Vector3(half_w * side, 0.0, -half_d * side)
		var c := xf * Vector3(half_w * side, rise, 0.0)
		batch.triangle(
			a, b, c, Vector2(0.0, 0.0), Vector2(size.y, 0.0), Vector2(size.y * 0.5, rise)
		)


## Four slopes. The ridge runs along the longer side.
static func hip(
	batch: MeshBatch,
	xf: Transform3D,
	size: Vector2,
	pitch: float,
	overhang: float = 0.6,
	thickness: float = 0.14
) -> float:
	if size.y > size.x:
		var turned := Transform3D(xf.basis * Basis(Vector3.UP, PI * 0.5), xf.origin)
		return hip(batch, turned, Vector2(size.y, size.x), pitch, overhang, thickness)
	var half_w := size.x * 0.5 + overhang
	var half_d := size.y * 0.5 + overhang
	var low := -overhang * pitch
	var rise := size.y * 0.5 * pitch
	var ridge := maxf(half_w - half_d, 0.0)
	for side: float in [1.0, -1.0]:
		_slope(
			batch,
			xf,
			Vector3(-half_w * side, low, half_d * side),
			Vector3(half_w * side, low, half_d * side),
			Vector3(ridge * side, rise, 0.0),
			Vector3(-ridge * side, rise, 0.0),
			thickness
		)
		_slope(
			batch,
			xf,
			Vector3(half_w * side, low, half_d * side),
			Vector3(half_w * side, low, -half_d * side),
			Vector3(ridge * side, rise, 0.0),
			Vector3(ridge * side, rise, 0.0),
			thickness
		)
	return rise


## One slope rising from the front (+z) to the back.
static func shed(
	batch: MeshBatch, xf: Transform3D, size: Vector2, rise: float, overhang: float = 0.35
) -> void:
	var half_w := size.x * 0.5 + overhang
	var half_d := size.y * 0.5 + overhang
	var pitch := rise / maxf(size.y, 0.1)
	var low := -overhang * pitch
	var high := rise + overhang * pitch
	_slope(
		batch,
		xf,
		Vector3(-half_w, low, half_d),
		Vector3(half_w, low, half_d),
		Vector3(half_w, high, -half_d),
		Vector3(-half_w, high, -half_d),
		0.12
	)


## Flat roof with a parapet all around. Origin at wall top; adds the deck,
## the inner faces and the coping. `outer` also draws the outer faces.
static func parapet(
	batch: MeshBatch,
	xf: Transform3D,
	size: Vector2,
	height: float,
	thickness: float = 0.25,
	outer: bool = true
) -> void:
	var w := size.x * 0.5
	var d := size.y * 0.5
	var iw := w - thickness
	var id := d - thickness
	var corners := [Vector2(-w, d), Vector2(w, d), Vector2(w, -d), Vector2(-w, -d)]
	var inner := [Vector2(-iw, id), Vector2(iw, id), Vector2(iw, -id), Vector2(-iw, -id)]
	for i in 4:
		var a: Vector2 = corners[i]
		var b: Vector2 = corners[(i + 1) % 4]
		var ia: Vector2 = inner[i]
		var ib: Vector2 = inner[(i + 1) % 4]
		if outer:
			batch.rect(
				xf * Vector3(a.x, 0.0, a.y),
				xf * Vector3(b.x, 0.0, b.y),
				xf * Vector3(b.x, height, b.y),
				xf * Vector3(a.x, height, a.y)
			)
		batch.rect(
			xf * Vector3(ib.x, 0.0, ib.y),
			xf * Vector3(ia.x, 0.0, ia.y),
			xf * Vector3(ia.x, height, ia.y),
			xf * Vector3(ib.x, height, ib.y)
		)
		batch.rect(
			xf * Vector3(a.x, height, a.y),
			xf * Vector3(b.x, height, b.y),
			xf * Vector3(ib.x, height, ib.y),
			xf * Vector3(ia.x, height, ia.y)
		)


static func deck(batch: MeshBatch, xf: Transform3D, size: Vector2, y: float = 0.0) -> void:
	ShapeKit.floor_rect(
		batch, xf, -size.x * 0.5, size.x * 0.5, -size.y * 0.5, size.y * 0.5, y
	)


## Sloped slab: top face plus eave and side edges and the soffit.
static func _slope(
	batch: MeshBatch,
	xf: Transform3D,
	a: Vector3,
	b: Vector3,
	c: Vector3,
	d: Vector3,
	thickness: float
) -> void:
	var up := Vector3(0.0, thickness, 0.0)
	var ga := xf * a
	var gb := xf * b
	var gc := xf * c
	var gd := xf * d
	var lift := xf.basis * up
	var u := a.distance_to(b)
	var rise := ((a + b) * 0.5).distance_to((c + d) * 0.5)
	var inset := (u - c.distance_to(d)) * 0.5
	batch.quad(
		ga + lift,
		gb + lift,
		gc + lift,
		gd + lift,
		Vector2(0.0, 0.0),
		Vector2(u, 0.0),
		Vector2(u - inset, rise),
		Vector2(inset, rise)
	)
	batch.quad(
		ga,
		gb,
		gb + lift,
		ga + lift,
		Vector2(0.0, 0.0),
		Vector2(u, 0.0),
		Vector2(u, thickness),
		Vector2(0.0, thickness)
	)
	batch.quad(
		gb,
		ga,
		gd,
		gc,
		Vector2(0.0, 0.0),
		Vector2(u, 0.0),
		Vector2(u - inset, rise),
		Vector2(inset, rise)
	)
	if inset < 0.01:
		batch.quad(
			gb,
			gc,
			gc + lift,
			gb + lift,
			Vector2(0.0, 0.0),
			Vector2(rise, 0.0),
			Vector2(rise, thickness),
			Vector2(0.0, thickness)
		)
		batch.quad(
			gd,
			ga,
			ga + lift,
			gd + lift,
			Vector2(0.0, 0.0),
			Vector2(rise, 0.0),
			Vector2(rise, thickness),
			Vector2(0.0, thickness)
		)
