class_name StreetProps
extends RefCounted
## Street furniture. Everything faces +z: lamp arms reach over the road that
## lies in front, benches look at it, signal heads face the traffic.

const POST := Color("#3E464B")
const GLOW_WARM := Color("#FFDCA8")


static func add_all() -> void:
	_lamp_post()
	_garden_lamp()
	_signal_post()
	_signal_mast()
	_bench(&"bench", Color("#9C6B41"), POST)
	_bench(&"bench_stone", Color("#CFC8BA"), Color("#B9B2A5"))
	_bin()
	_hydrant()
	_mailbox()
	_cone()
	_bollard()
	_bike_rack()
	_planter()
	_cafe_set()
	_meter()


static func _at(x: float, y: float, z: float) -> Transform3D:
	return Transform3D(Basis.IDENTITY, Vector3(x, y, z))


static func _pole(
	batch: MeshBatch,
	x: float,
	z: float,
	low: float,
	high: float,
	r0: float,
	r1: float,
	sides: int = 8
) -> void:
	ShapeKit.cylinder(batch, _at(x, low, z), r0, r1, high - low, sides, true)


static func _lamp_post() -> void:
	var kind := PropLibrary.add(&"lamp_post", true).body(Vector3(0.2, 5.0, 0.2))
	for step in 2:
		var solid := MeshBatch.new()
		var sides := 8 if step == 0 else 4
		solid.pen(POST, Mat.METAL, 120, 90)
		_pole(solid, 0.0, 0.0, 0.0, 0.9, 0.13, 0.1, sides)
		_pole(solid, 0.0, 0.0, 0.9, 7.2, 0.085, 0.055, sides)
		var arm := PackedVector3Array()
		for i in 5 if step == 0 else 2:
			var t := i / 4.0 if step == 0 else float(i)
			arm.append(
				Vector3(0.0, 7.1 + 0.62 * sin(t * PI * 0.5), 2.2 * (1.0 - cos(t * PI * 0.5)))
			)
		ShapeKit.tube(solid, arm, 0.045, 6 if step == 0 else 4)
		ShapeKit.box(solid, _at(0.0, 7.66, 2.42), Vector3(0.28, 0.11, 0.74), ShapeKit.ALL)
		solid.pen(GLOW_WARM, Mat.STUCCO | Mat.DRY, 90, 0, 127)
		ShapeKit.box(solid, _at(0.0, 7.62, 2.44), Vector3(0.2, 0.05, 0.6), ShapeKit.ALL)
		kind.lod(solid, null, 0.0 if step == 0 else 60.0, 60.0 if step == 0 else 420.0)


static func _garden_lamp() -> void:
	var solid := MeshBatch.new()
	solid.pen(Color("#2F3A35"), Mat.METAL, 120, 90)
	_pole(solid, 0, 0, 0.0, 0.5, 0.12, 0.07)
	_pole(solid, 0, 0, 0.5, 3.4, 0.05, 0.04)
	_pole(solid, 0, 0, 3.4, 3.48, 0.13, 0.13)
	_pole(solid, 0, 0, 3.92, 4.02, 0.2, 0.05)
	solid.pen(GLOW_WARM, Mat.STUCCO | Mat.DRY, 90, 0, 110)
	ShapeKit.lathe(
		solid,
		_at(0, 3.48, 0),
		PackedVector2Array(
			[Vector2(0.08, 0), Vector2(0.2, 0.13), Vector2(0.2, 0.3), Vector2(0.1, 0.44)]
		),
		8
	)
	PropLibrary.add(&"garden_lamp", true).lod(solid, null, 0.0, 260.0).body(Vector3(0.2, 3.4, 0.2))


## Three round lenses in a dark box, facing +z, centred at (x, y, z).
static func _head(batch: MeshBatch, x: float, y: float, z: float, sides: int = 8) -> void:
	batch.pen(Color("#24282B"), Mat.PAINT, 120)
	ShapeKit.box(batch, _at(x, y - 0.52, z), Vector3(0.36, 1.04, 0.2), ShapeKit.ALL)
	var tones: Array[Color] = [Color("#FF3B28"), Color("#FFC22E"), Color("#35E27A")]
	for i in 3:
		var at := Vector3(x, y + 0.33 - 0.33 * i, z + 0.105)
		batch.pen(tones[i], Mat.STUCCO | Mat.DRY, 70, 0, i + 1)
		var face := Transform3D(Basis(Vector3.RIGHT, Vector3.BACK, Vector3.DOWN), at)
		ShapeKit.disc(batch, face, 0.125, sides)
		batch.pen(Color("#1B1E20"), Mat.PAINT, 120)
		ShapeKit.box(
			batch, _at(at.x, at.y + 0.12, at.z + 0.09), Vector3(0.28, 0.03, 0.2), ShapeKit.ALL
		)


## Walk / wait box looking along +x (over the crossing).
static func _walk_head(batch: MeshBatch, y: float) -> void:
	batch.pen(Color("#24282B"), Mat.PAINT, 120)
	ShapeKit.box(batch, _at(0.2, y - 0.3, 0.0), Vector3(0.2, 0.62, 0.32), ShapeKit.ALL)
	for i in 2:
		var tone := Color("#FF5A3C") if i == 0 else Color("#5CF08C")
		batch.pen(tone, Mat.STUCCO | Mat.DRY, 70, 0, 5 if i == 0 else 4)
		ShapeKit.box(
			batch,
			_at(0.305, y + (0.04 if i == 0 else -0.24), 0.0),
			Vector3(0.012, 0.2, 0.2),
			ShapeKit.ALL
		)


static func _signal_post() -> void:
	var kind := PropLibrary.add(&"signal_post", true).body(Vector3(0.2, 3.6, 0.2))
	for step in 2:
		var solid := MeshBatch.new()
		solid.pen(POST, Mat.METAL, 120, 90)
		_pole(solid, 0, 0, 0.0, 3.1, 0.08, 0.07, 8 if step == 0 else 4)
		_head(solid, 0.0, 3.6, 0.02, 8 if step == 0 else 4)
		if step == 0:
			_walk_head(solid, 2.4)
		kind.lod(solid, null, 0.0 if step == 0 else 60.0, 60.0 if step == 0 else 300.0, &"signal")


static func _signal_mast() -> void:
	var kind := PropLibrary.add(&"signal_mast", true).body(Vector3(0.24, 5.0, 0.24))
	for step in 2:
		var solid := MeshBatch.new()
		solid.pen(POST, Mat.METAL, 120, 90)
		_pole(solid, 0, 0, 0.0, 6.0, 0.12, 0.085, 8 if step == 0 else 4)
		ShapeKit.beam(solid, Vector3(0, 5.8, 0), Vector3(-5.6, 6.05, 0), 0.1, 0.12)
		_head(solid, -5.2, 5.5, 0.08, 8 if step == 0 else 4)
		_head(solid, 0.0, 3.5, 0.14, 8 if step == 0 else 4)
		if step == 0:
			_walk_head(solid, 2.4)
		kind.lod(solid, null, 0.0 if step == 0 else 60.0, 60.0 if step == 0 else 320.0, &"signal")


static func _bench(name: StringName, wood: Color, iron: Color) -> void:
	var solid := MeshBatch.new()
	var is_stone := name == &"bench_stone"
	solid.pen(
		iron, Mat.CONCRETE if is_stone else Mat.METAL, 0 if is_stone else 120, 0 if is_stone else 80
	)
	for x: float in [-0.72, 0.72]:
		if is_stone:
			ShapeKit.box(solid, _at(x, 0, 0), Vector3(0.16, 0.4, 0.42))
			continue
		ShapeKit.box(solid, _at(x, 0, 0.18), Vector3(0.06, 0.42, 0.06))
		ShapeKit.box(solid, _at(x, 0, -0.2), Vector3(0.06, 0.42, 0.06))
		ShapeKit.beam(
			solid, Vector3(x, 0.4, -0.2), Vector3(x, 0.92, -0.32), 0.05, 0.06, Vector3.BACK
		)
		ShapeKit.beam(solid, Vector3(x, 0.4, -0.22), Vector3(x, 0.4, 0.22), 0.06, 0.05)
	if is_stone:
		solid.pen(wood, Mat.TERRAZZO)
		ShapeKit.box(solid, _at(0, 0.4, 0), Vector3(1.8, 0.1, 0.5), ShapeKit.ALL)
	else:
		solid.pen(wood, Mat.PLANKS)
		for i in 4:
			ShapeKit.box(
				solid, _at(0, 0.42, -0.16 + i * 0.115), Vector3(1.7, 0.035, 0.09), ShapeKit.ALL
			)
		for i in 3:
			var y := 0.56 + i * 0.14
			ShapeKit.box(
				solid, _at(0, y, -0.21 - (y - 0.4) * 0.23), Vector3(1.7, 0.09, 0.03), ShapeKit.ALL
			)
	PropLibrary.add(name).lod(solid, null, 0.0, 95.0).body(Vector3(1.7, 0.5, 0.5))


static func _bin() -> void:
	var solid := MeshBatch.new()
	solid.pen(Color("#2F7A5B"), Mat.PAINT, 130)
	ShapeKit.lathe(
		solid,
		_at(0, 0, 0),
		PackedVector2Array(
			[
				Vector2(0.19, 0.02),
				Vector2(0.235, 0.74),
				Vector2(0.25, 0.76),
				Vector2(0.25, 0.82),
				Vector2(0.2, 0.86),
				Vector2(0.19, 0.6)
			]
		),
		10
	)
	solid.pen(Color("#1E2326"), Mat.PAINT, 200)
	ShapeKit.disc(solid, _at(0, 0.62, 0), 0.2, 8)
	PropLibrary.add(&"bin").lod(solid, null, 0.0, 80.0).body(Vector3(0.46, 0.86, 0.46), 14.0)


static func _hydrant() -> void:
	var solid := MeshBatch.new()
	solid.pen(Color("#D9482F"), Mat.PAINT, 100)
	_pole(solid, 0, 0, 0.0, 0.08, 0.17, 0.17)
	_pole(solid, 0, 0, 0.08, 0.56, 0.11, 0.1)
	ShapeKit.lathe(
		solid,
		_at(0, 0.56, 0),
		PackedVector2Array(
			[Vector2(0.14, 0), Vector2(0.14, 0.04), Vector2(0.1, 0.13), Vector2(0.02, 0.17)]
		),
		8
	)
	solid.pen(Color("#E9E2D2"), Mat.PAINT, 100)
	for side: float in [-1.0, 1.0]:
		ShapeKit.beam(solid, Vector3(side * 0.08, 0.42, 0), Vector3(side * 0.19, 0.42, 0), 0.1, 0.1)
	ShapeKit.beam(solid, Vector3(0, 0.36, 0.08), Vector3(0, 0.36, 0.2), 0.13, 0.13)
	PropLibrary.add(&"hydrant").lod(solid, null, 0.0, 70.0).body(Vector3(0.3, 0.72, 0.3))


static func _mailbox() -> void:
	var solid := MeshBatch.new()
	solid.pen(Color("#8A5A3A"), Mat.PLANKS)
	ShapeKit.box(solid, _at(0, 0, 0), Vector3(0.08, 1.0, 0.08))
	solid.pen(Color("#E9E2D2"), Mat.PAINT, 120)
	ShapeKit.box(solid, _at(0, 1.0, 0), Vector3(0.24, 0.22, 0.4), ShapeKit.ALL)
	solid.pen(Color("#C9482F"), Mat.PAINT, 120)
	ShapeKit.box(solid, _at(0.13, 1.12, 0.05), Vector3(0.02, 0.16, 0.04), ShapeKit.ALL)
	PropLibrary.add(&"mailbox").lod(solid, null, 0.0, 70.0).body(Vector3(0.26, 1.2, 0.4), 9.0)


static func _cone() -> void:
	var solid := MeshBatch.new()
	solid.pen(Color("#E8602C"), Mat.PAINT, 150)
	ShapeKit.box(solid, _at(0, 0, 0), Vector3(0.38, 0.035, 0.38))
	_pole(solid, 0, 0, 0.03, 0.3, 0.14, 0.09)
	_pole(solid, 0, 0, 0.46, 0.7, 0.062, 0.025)
	solid.pen(Color("#F6F2E8"), Mat.PAINT, 90)
	_pole(solid, 0, 0, 0.3, 0.46, 0.09, 0.062)
	PropLibrary.add(&"cone").lod(solid, null, 0.0, 70.0).body(Vector3(0.36, 0.68, 0.36), 3.0)


static func _bollard() -> void:
	var solid := MeshBatch.new()
	solid.pen(Color("#4A5257"), Mat.METAL, 130, 60)
	_pole(solid, 0, 0, 0.0, 0.78, 0.075, 0.075)
	ShapeKit.lathe(
		solid,
		_at(0, 0.78, 0),
		PackedVector2Array([Vector2(0.09, 0), Vector2(0.08, 0.06), Vector2(0.01, 0.1)]),
		8
	)
	solid.pen(Color("#E6B23C"), Mat.PAINT, 90)
	_pole(solid, 0, 0, 0.62, 0.7, 0.079, 0.079)
	PropLibrary.add(&"bollard").lod(solid, null, 0.0, 75.0).body(Vector3(0.18, 0.86, 0.18))


static func _bike_rack() -> void:
	var solid := MeshBatch.new()
	solid.pen(Color("#7E888D"), Mat.METAL, 90, 160)
	for i in 4:
		var x := -0.9 + i * 0.6
		ShapeKit.tube(
			solid,
			PackedVector3Array(
				[
					Vector3(x, 0, -0.35),
					Vector3(x, 0.62, -0.3),
					Vector3(x, 0.8, 0),
					Vector3(x, 0.62, 0.3),
					Vector3(x, 0, 0.35)
				]
			),
			0.025
		)
	PropLibrary.add(&"bike_rack").lod(solid, null, 0.0, 70.0).body(Vector3(2.0, 0.8, 0.3))


static func _planter() -> void:
	var solid := MeshBatch.new()
	solid.pen(Color("#D3CCBE"), Mat.CONCRETE)
	ShapeKit.lathe(
		solid,
		_at(0, 0, 0),
		PackedVector2Array(
			[
				Vector2(0.42, 0),
				Vector2(0.62, 0.5),
				Vector2(0.66, 0.52),
				Vector2(0.66, 0.6),
				Vector2(0.56, 0.6),
				Vector2(0.54, 0.5)
			]
		),
		12
	)
	solid.pen(Color("#6B5440"), Mat.CONCRETE)
	ShapeKit.disc(solid, _at(0, 0.52, 0), 0.55, 12)
	var leaves := MeshBatch.new()
	var random := RandomNumberGenerator.new()
	random.seed = 12
	LeafKit.pen(leaves, Color("#E6F0D8"), 0.05, 0.4, 0.2, 0.5)
	LeafKit.blob(
		leaves,
		Vector3(0, 0.85, 0),
		Vector3(0.55, 0.42, 0.55),
		14,
		0.7,
		LeafKit.cluster_uv(LeafKit.FINE),
		Vector3(0, 0.75, 0),
		0.6,
		random
	)
	PropLibrary.add(&"planter").lod(solid, leaves, 0.0, 95.0).body(Vector3(1.1, 0.6, 1.1))


static func _cafe_set() -> void:
	var solid := MeshBatch.new()
	solid.pen(POST, Mat.METAL, 120, 80)
	_pole(solid, 0, 0, 0.0, 2.3, 0.03, 0.03, 6)
	_pole(solid, 0, 0, 0.0, 0.04, 0.26, 0.22, 8)
	solid.pen(Color("#EFE8DA"), Mat.PAINT, 80)
	_pole(solid, 0, 0, 0.71, 0.74, 0.42, 0.42, 12)
	solid.pen(Color("#C9563C"), Mat.FABRIC)
	ShapeKit.lathe(
		solid,
		_at(0, 2.0, 0),
		PackedVector2Array([Vector2(1.25, 0), Vector2(1.25, 0.1), Vector2(0.03, 0.42)]),
		8
	)
	solid.color = Color("#7C3524")
	ShapeKit.lathe(
		solid, _at(0, 2.0, 0), PackedVector2Array([Vector2(0.03, 0.4), Vector2(1.24, 0.02)]), 8
	)
	for i in 3:
		var turn := TAU * i / 3.0 + 0.4
		chair(
			solid,
			Transform3D(Basis(Vector3.UP, turn), Vector3(sin(turn), 0, cos(turn)) * -0.78),
			Color("#E9DFC8")
		)
	PropLibrary.add(&"cafe_set").lod(solid, null, 0.0, 95.0).body(Vector3(0.7, 0.76, 0.7))


## Light chair standing on the frame, its sitter looking along +z.
static func chair(solid: MeshBatch, xf: Transform3D, tone: Color) -> void:
	solid.pen(tone, Mat.PAINT, 120)
	for x: float in [-0.18, 0.18]:
		for z: float in [-0.18, 0.18]:
			ShapeKit.box(
				solid,
				xf.translated_local(Vector3(x, 0, z)),
				Vector3(0.03, 0.44, 0.03),
				ShapeKit.SIDES
			)
	ShapeKit.box(
		solid, xf.translated_local(Vector3(0, 0.44, 0)), Vector3(0.42, 0.04, 0.42), ShapeKit.ALL
	)
	ShapeKit.box(
		solid, xf.translated_local(Vector3(0, 0.5, -0.2)), Vector3(0.42, 0.4, 0.03), ShapeKit.ALL
	)


static func _meter() -> void:
	var solid := MeshBatch.new()
	solid.pen(Color("#59636A"), Mat.METAL, 120, 90)
	_pole(solid, 0, 0, 0.0, 1.1, 0.03, 0.03, 6)
	solid.pen(Color("#2E6F8E"), Mat.PAINT, 100)
	ShapeKit.box(solid, _at(0, 1.1, 0), Vector3(0.18, 0.3, 0.13), ShapeKit.ALL)
	solid.pen(Color("#DCE9E4"), Mat.PAINT | Mat.DRY, 60, 0, 40)
	ShapeKit.box(solid, _at(0, 1.24, 0.067), Vector3(0.12, 0.08, 0.004), ShapeKit.ALL)
	PropLibrary.add(&"meter").lod(solid, null, 0.0, 60.0).body(Vector3(0.18, 1.4, 0.14), 16.0)
