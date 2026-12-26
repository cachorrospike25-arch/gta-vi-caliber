class_name SiteProps
extends RefCounted
## Things lying around workshops, harbours, beaches and farms.


static func add_all() -> void:
	_crates()
	_barrels()
	_pallet()
	_tyres()
	_firewood()
	_boat()
	_lounger()
	_umbrella()
	_hay()
	_drum()
	_nets()


static func _at(x: float, y: float, z: float, turn: float = 0.0) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, turn), Vector3(x, y, z))


static func _crate(batch: MeshBatch, xf: Transform3D, size: float, tone: Color) -> void:
	batch.pen(tone, Mat.PLANKS)
	ShapeKit.box(batch, xf, Vector3.ONE * size * 0.96)
	batch.pen(tone.darkened(0.18), Mat.PLANKS)
	var h := size * 0.5
	for y: float in [0.0, size - 0.08]:
		for z: float in [-h, h]:
			ShapeKit.box(
				batch,
				xf.translated_local(Vector3(0, y, z)),
				Vector3(size, 0.08, 0.03),
				ShapeKit.ALL
			)
		for x: float in [-h, h]:
			ShapeKit.box(
				batch,
				xf.translated_local(Vector3(x, y, 0)),
				Vector3(0.03, 0.08, size),
				ShapeKit.ALL
			)


static func _crates() -> void:
	var solid := MeshBatch.new()
	_crate(solid, _at(-0.45, 0, 0, 0.1), 0.85, Color("#C49A6A"))
	_crate(solid, _at(0.5, 0, 0.12, -0.2), 0.7, Color("#A9835A"))
	_crate(solid, _at(-0.3, 0.82, -0.02, 0.5), 0.6, Color("#BC935F"))
	PropLibrary.add(&"crates").lod(solid, null, 0.0, 95.0).body(Vector3(1.8, 0.85, 0.9))


static func _barrels() -> void:
	var solid := MeshBatch.new()
	var tones: Array[Color] = [Color("#2F6F8F"), Color("#B5532A"), Color("#4C6B4A")]
	for i in 3:
		solid.pen(tones[i], Mat.METAL, 110, 60)
		var xf := _at(cos(i * 2.1) * 0.38, 0, sin(i * 2.1) * 0.38)
		ShapeKit.lathe(
			solid,
			xf,
			PackedVector2Array(
				[
					Vector2(0.28, 0),
					Vector2(0.28, 0.29),
					Vector2(0.3, 0.31),
					Vector2(0.28, 0.33),
					Vector2(0.28, 0.57),
					Vector2(0.3, 0.59),
					Vector2(0.28, 0.61),
					Vector2(0.28, 0.88)
				]
			),
			10
		)
		ShapeKit.disc(solid, xf.translated_local(Vector3(0, 0.86, 0)), 0.27, 10)
	PropLibrary.add(&"barrels").lod(solid, null, 0.0, 95.0).body(Vector3(1.2, 0.88, 1.2))


static func _pallet() -> void:
	var solid := MeshBatch.new()
	solid.pen(Color("#B08A60"), Mat.PLANKS)
	for i in 3:
		ShapeKit.box(solid, _at(-0.5 + i * 0.5, 0, 0), Vector3(0.1, 0.1, 1.0))
	for i in 6:
		ShapeKit.box(solid, _at(0, 0.1, -0.44 + i * 0.176), Vector3(1.2, 0.025, 0.13), ShapeKit.ALL)
	solid.pen(Color("#D9CDB6"), Mat.FABRIC)
	for i in 6:
		var row := i / 2
		ShapeKit.box(
			solid,
			_at(-0.28 + (i % 2) * 0.56, 0.125 + row * 0.24, 0.0, 0.03 * i),
			Vector3(0.52, 0.22, 0.86)
		)
	PropLibrary.add(&"pallet").lod(solid, null, 0.0, 90.0).body(Vector3(1.2, 0.85, 1.0))


static func _ring(batch: MeshBatch, xf: Transform3D, radius: float, thick: float) -> void:
	ShapeKit.lathe(
		batch,
		xf,
		PackedVector2Array(
			[
				Vector2(radius * 0.62, 0.0),
				Vector2(radius * 0.94, 0.0),
				Vector2(radius, thick * 0.25),
				Vector2(radius, thick * 0.75),
				Vector2(radius * 0.94, thick),
				Vector2(radius * 0.62, thick),
				Vector2(radius * 0.62, 0.0)
			]
		),
		12
	)


static func _tyres() -> void:
	var solid := MeshBatch.new()
	solid.pen(Color("#33363A"), Mat.PAINT, 215)
	for i in 4:
		_ring(solid, _at(0.03 * (i % 2), i * 0.21, 0.02 * i), 0.33, 0.21)
	for i in 2:
		_ring(solid, _at(0.72, i * 0.21, 0.1), 0.33, 0.21)
	PropLibrary.add(&"tyres").lod(solid, null, 0.0, 85.0).body(Vector3(1.3, 0.8, 0.66))


static func _firewood() -> void:
	var solid := MeshBatch.new()
	for row in 4:
		for i in 6:
			solid.pen(Color("#A67F58").darkened(0.05 * ((i * 7 + row) % 4)), Mat.BARK)
			var at := Vector3(-0.75 + i * 0.27 + (row % 2) * 0.12, 0.12 + row * 0.21, 0.0)
			ShapeKit.beam(solid, at + Vector3(0, 0, -0.45), at + Vector3(0, 0, 0.45), 0.21, 0.19)
	PropLibrary.add(&"firewood").lod(solid, null, 0.0, 80.0).body(Vector3(1.8, 0.9, 0.9))


## Open wooden fishing boat, bow toward +z, lying on its keel.
static func _boat() -> void:
	var solid := MeshBatch.new()
	var stations: Array[Vector3] = [
		Vector3(0.55, 0.0, -2.1),
		Vector3(0.78, 0.0, -1.0),
		Vector3(0.8, 0.0, 0.2),
		Vector3(0.6, 0.06, 1.4),
		Vector3(0.05, 0.3, 2.5)
	]
	for inner in 2:
		for side: float in [-1.0, 1.0]:
			for i in 4:
				var a := stations[i]
				var b := stations[i + 1]
				var shrink := 0.92 if inner == 1 else 1.0
				var lift := 0.05 if inner == 1 else 0.0
				var k0 := Vector3(side * a.x * 0.35, a.y + lift, a.z * shrink)
				var k1 := Vector3(side * b.x * 0.35, b.y + lift, b.z * shrink)
				var g0 := Vector3(side * a.x * shrink, 0.62 + a.y * 0.6, a.z * shrink)
				var g1 := Vector3(side * b.x * shrink, 0.62 + b.y * 0.6, b.z * shrink)
				var is_out := (inner == 0) == (side > 0.0)
				solid.pen(Color("#2F6FA0") if inner == 0 else Color("#D8C49A"), Mat.PLANKS)
				if is_out:
					solid.rect(k0, g0, g1, k1)
				else:
					solid.rect(k1, g1, g0, k0)
				var f0 := Vector3(0, a.y + lift, a.z * shrink)
				var f1 := Vector3(0, b.y + lift, b.z * shrink)
				if (inner == 1) == (side > 0.0):
					solid.rect(f1, k1, k0, f0)
				else:
					solid.rect(f0, k0, k1, f1)
	solid.pen(Color("#E8E2D2"), Mat.PLANKS)
	ShapeKit.box(solid, _at(0, 0.02, -2.1), Vector3(1.05, 0.62, 0.06), ShapeKit.ALL)
	for z: float in [-1.4, 0.0, 1.1]:
		ShapeKit.box(
			solid, _at(0, 0.42, z), Vector3(1.35 if z < 1.0 else 1.05, 0.04, 0.24), ShapeKit.ALL
		)
	for side: float in [-1.0, 1.0]:
		for i in 4:
			var a := stations[i]
			var b := stations[i + 1]
			ShapeKit.beam(
				solid,
				Vector3(side * a.x, 0.63 + a.y * 0.6, a.z),
				Vector3(side * b.x, 0.63 + b.y * 0.6, b.z),
				0.08,
				0.05
			)
	PropLibrary.add(&"boat_small").lod(solid, null, 0.0, 170.0).body(Vector3(1.5, 0.62, 4.4))


static func _lounger() -> void:
	var solid := MeshBatch.new()
	solid.pen(Color("#F2ECDD"), Mat.PAINT, 120)
	for x: float in [-0.28, 0.28]:
		ShapeKit.beam(solid, Vector3(x, 0.3, -0.35), Vector3(x, 0.3, 1.0), 0.05, 0.05)
		ShapeKit.beam(solid, Vector3(x, 0.3, -0.35), Vector3(x, 0.78, -0.95), 0.05, 0.05)
		for z: float in [-0.3, 0.9]:
			ShapeKit.box(solid, _at(x, 0, z), Vector3(0.05, 0.3, 0.05))
	solid.pen(Color("#3FA7A0"), Mat.FABRIC)
	ShapeKit.box(solid, _at(0, 0.32, 0.33), Vector3(0.58, 0.05, 1.3), ShapeKit.ALL)
	ShapeKit.beam(solid, Vector3(0, 0.35, -0.33), Vector3(0, 0.82, -0.93), 0.58, 0.05)
	PropLibrary.add(&"lounger").lod(solid, null, 0.0, 95.0)


static func _umbrella() -> void:
	var solid := MeshBatch.new()
	solid.pen(Color("#EDE8DC"), Mat.PAINT, 100)
	ShapeKit.cylinder(solid, _at(0, -0.2, 0), 0.03, 0.025, 2.5, 6)
	var tilt := Transform3D(Basis(Vector3.RIGHT, 0.12), Vector3(0, 2.0, 0))
	for i in 10:
		solid.pen(Color.WHITE if i % 2 == 0 else Color("#E07A3C"), Mat.FABRIC)
		var a0 := -TAU * i / 10.0
		var a1 := -TAU * (i + 1) / 10.0
		var p0 := tilt * Vector3(cos(a0) * 1.25, 0.0, sin(a0) * 1.25)
		var p1 := tilt * Vector3(cos(a1) * 1.25, 0.0, sin(a1) * 1.25)
		var top := tilt * Vector3(0, 0.42, 0)
		solid.triangle(p0, p1, top, Vector2.ZERO, Vector2.RIGHT, Vector2.ONE)
		solid.color = solid.color.darkened(0.35)
		solid.triangle(p1, p0, top, Vector2.ZERO, Vector2.RIGHT, Vector2.ONE)
	PropLibrary.add(&"umbrella").lod(solid, null, 0.0, 190.0).body(Vector3(0.1, 2.0, 0.1))


static func _hay() -> void:
	var solid := MeshBatch.new()
	solid.pen(Color("#E2C57A"), Mat.THATCH)
	var lying := Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, 0.75, -0.6))
	ShapeKit.cylinder(solid, lying, 0.75, 0.75, 1.2, 14, true)
	ShapeKit.disc(solid, lying.rotated_local(Vector3.RIGHT, PI), 0.75, 14)
	PropLibrary.add(&"hay").lod(solid, null, 0.0, 240.0).body(Vector3(1.4, 1.45, 1.2))


static func _drum() -> void:
	var solid := MeshBatch.new()
	solid.pen(Color("#B08A60"), Mat.PLANKS)
	var axis := Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, 0.7, -0.45))
	ShapeKit.cylinder(solid, axis, 0.4, 0.4, 0.9, 10, false)
	for z: float in [0.0, 0.84]:
		ShapeKit.cylinder(solid, axis.translated_local(Vector3(0, z, 0)), 0.7, 0.7, 0.08, 14, true)
		ShapeKit.disc(
			solid, axis.translated_local(Vector3(0, z, 0)).rotated_local(Vector3.RIGHT, PI), 0.7, 14
		)
	PropLibrary.add(&"drum").lod(solid, null, 0.0, 90.0).body(Vector3(1.3, 1.4, 0.95))


static func _nets() -> void:
	var solid := MeshBatch.new()
	var tones: Array[Color] = [Color("#3F8F86"), Color("#D98A3C"), Color("#4C6E8F")]
	for i in 3:
		solid.pen(tones[i], Mat.HEDGE, 230)
		ShapeKit.lathe(
			solid,
			_at(cos(i * 2.1) * 0.5, 0, sin(i * 2.1) * 0.4),
			PackedVector2Array(
				[Vector2(0.62, 0), Vector2(0.5, 0.22), Vector2(0.05, 0.36 + 0.08 * i)]
			),
			9
		)
	solid.pen(Color("#F0E6D0"), Mat.PAINT, 120)
	for i in 5:
		ShapeKit.lathe(
			solid,
			_at(cos(i * 1.3) * 0.7, 0.06, sin(i * 1.3) * 0.6),
			PackedVector2Array([Vector2(0, -0.08), Vector2(0.09, 0), Vector2(0, 0.08)]),
			6
		)
	PropLibrary.add(&"nets").lod(solid, null, 0.0, 85.0)
