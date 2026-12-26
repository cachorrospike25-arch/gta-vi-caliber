class_name NatureProps
extends RefCounted
## Low plants, crops and stones.

static var _random: RandomNumberGenerator = RandomNumberGenerator.new()


static func add_all() -> void:
	_shrub(&"shrub", LeafKit.FINE, 0.62, Color("#E9F2DA"))
	_shrub(&"shrub_bloom", LeafKit.BLOSSOM, 0.55, Color("#FFB7C8"))
	_shrub(&"bush", LeafKit.BROAD, 1.15, Color("#DCE8CC"))
	_banana()
	_fronds(&"fern", LeafKit.FROND_FERN, 9, Vector2(0.95, 0.4), 0.95, 60.0)
	_tuft(&"grass", LeafKit.GRASS, Vector2(0.9, 0.62), 3, 55.0)
	_tuft(&"grass_dry", LeafKit.DRY_GRASS, Vector2(0.85, 0.72), 3, 55.0)
	_tuft(&"grass_beach", LeafKit.DEAD_GRASS, Vector2(0.8, 0.6), 3, 55.0)
	_tuft(&"flowers", LeafKit.FLOWERS, Vector2(0.8, 0.78), 3, 60.0)
	_tuft(&"reeds", LeafKit.REED, Vector2(1.3, 2.0), 3, 90.0)
	_tuft(&"agave", LeafKit.AGAVE, Vector2(1.5, 1.25), 4, 80.0)
	_crop(&"corn", LeafKit.CORN, 2.3)
	_crop(&"cane", LeafKit.CANE, 2.9)
	_rock(&"rock_small", Vector3(0.7, 0.5, 0.6), 80.0)
	_rock(&"rock", Vector3(1.7, 1.2, 1.4), 220.0)
	_rock(&"boulder", Vector3(3.6, 3.0, 3.2), 420.0)


static func _shrub(name: StringName, cell: int, radius: float, tint: Color) -> void:
	_random.seed = hash(name)
	var kind := PropLibrary.add(name)
	for step in 2:
		var leaves := MeshBatch.new()
		LeafKit.pen(leaves, tint, 0.05, 0.4, 0.0, 0.45)
		var heart := Vector3(0.0, radius * 0.55, 0.0)
		LeafKit.blob(
			leaves,
			heart,
			Vector3(radius, radius * 0.8, radius),
			16 if step == 0 else 5,
			radius * (1.15 if step == 0 else 1.7),
			LeafKit.cluster_uv(cell),
			heart,
			radius,
			_random
		)
		kind.lod(null, leaves, 0.0 if step == 0 else 32.0, 32.0 if step == 0 else 130.0)


static func _banana() -> void:
	_random.seed = 77
	var kind := PropLibrary.add(&"banana")
	for step in 2:
		var stem := MeshBatch.new()
		stem.pen(Color("#93A063"), Mat.BARK)
		var leaves := MeshBatch.new()
		for plant in 3:
			var turn := TAU * plant / 3.0
			var at := Vector3(cos(turn), 0.0, sin(turn)) * 0.55
			var tall := 2.3 + 0.5 * plant
			ShapeKit.cylinder(
				stem,
				Transform3D(Basis.IDENTITY, at),
				0.15,
				0.09,
				tall,
				6 if step == 0 else 4,
				false
			)
			var count := 7 if step == 0 else 4
			for i in count:
				LeafKit.pen(leaves, Color("#EEF6DC"), 0.35, 0.5, _random.randf(), 0.7)
				LeafKit.frond(
					leaves,
					at + Vector3.UP * (tall - 0.1),
					i * 2.4 + plant,
					lerpf(1.35, 0.35, float(i) / count),
					Vector2(2.1, 0.62),
					1.6,
					LeafKit.frond_uv(LeafKit.FROND_BANANA),
					4 if step == 0 else 2,
					0.35
				)
		kind.lod(stem, leaves, 0.0 if step == 0 else 40.0, 40.0 if step == 0 else 140.0)


static func _fronds(
	name: StringName, cell: int, count: int, size: Vector2, lift: float, reach: float
) -> void:
	_random.seed = hash(name)
	var leaves := MeshBatch.new()
	for i in count:
		LeafKit.pen(leaves, Color("#E4F0D6"), 0.06, 0.3, _random.randf(), 0.6)
		LeafKit.frond(
			leaves,
			Vector3.UP * 0.05,
			TAU * i / count + _random.randf_range(-0.2, 0.2),
			lift * _random.randf_range(0.7, 1.15),
			size * _random.randf_range(0.8, 1.1),
			1.3,
			LeafKit.frond_uv(cell),
			3,
			0.25
		)
	PropLibrary.add(name).lod(null, leaves, 0.0, reach)


static func _tuft(name: StringName, cell: int, size: Vector2, cards: int, reach: float) -> void:
	var leaves := MeshBatch.new()
	LeafKit.pen(leaves, Color.WHITE, 0.14 * size.y, 0.25, 0.3, 0.55)
	LeafKit.tuft(leaves, Vector3.DOWN * 0.04, size, cards, LeafKit.tall_uv(cell))
	PropLibrary.add(name).lod(null, leaves, 0.0, reach)


## A clump of a crop row, 1.6 m long; single crossed cards further away.
static func _crop(name: StringName, cell: int, height: float) -> void:
	_random.seed = hash(name)
	var kind := PropLibrary.add(name)
	var near := MeshBatch.new()
	for i in 3:
		LeafKit.pen(near, Color("#F2F6E6"), 0.22, 0.4, _random.randf(), 0.5)
		LeafKit.tuft(
			near,
			Vector3(0.0, 0.0, (i - 1) * 0.56),
			Vector2(1.15, height * _random.randf_range(0.9, 1.08)),
			2,
			LeafKit.tall_uv(cell),
			_random.randf() * PI
		)
	kind.lod(null, near, 0.0, 42.0)
	var far := MeshBatch.new()
	LeafKit.pen(far, Color("#E2E8D0"), 0.22, 0.1, 0.4, 0.4)
	LeafKit.tuft(far, Vector3.ZERO, Vector2(1.7, height), 2, LeafKit.tall_uv(cell), 0.7)
	kind.lod(null, far, 42.0, 170.0)


## Lumpy stone: a low sphere pushed in and out by noise.
static func _rock(name: StringName, size: Vector3, reach: float) -> void:
	_random.seed = hash(name)
	var noise := FastNoiseLite.new()
	noise.seed = hash(name)
	noise.frequency = 0.9
	var stone := MeshBatch.new()
	stone.pen(Color("#A79F92"), Mat.CONCRETE, 235)
	var rings := 7
	var sides := 11
	var points: Array[PackedVector3Array] = []
	for r in rings + 1:
		var line := PackedVector3Array()
		var pitch := PI * r / rings
		for s in sides + 1:
			var turn := -TAU * (s % sides) / sides
			var out := Vector3(sin(pitch) * cos(turn), -cos(pitch), sin(pitch) * sin(turn))
			var bump := (
				1.0 + noise.get_noise_3dv(out * 1.4) * 0.55 + noise.get_noise_3dv(out * 4.0) * 0.16
			)
			var at := out * bump * 0.5
			# Chipped faces instead of a potato.
			at = at.snapped(Vector3.ONE * 0.13).lerp(at, 0.45)
			line.append((at + Vector3.UP * 0.28) * size)
		points.append(line)
	for r in rings:
		for s in sides:
			var a := points[r][s]
			var b := points[r][s + 1]
			var c := points[r + 1][s + 1]
			var d := points[r + 1][s]
			stone.color.a = clampf(0.45 + a.y / size.y, 0.4, 1.0)
			stone.quad(
				a,
				b,
				c,
				d,
				Vector2(s * 0.5, a.y),
				Vector2(s * 0.5 + 0.5, b.y),
				Vector2(s * 0.5 + 0.5, c.y),
				Vector2(s * 0.5, d.y)
			)
	var kind := PropLibrary.add(name, reach > 300.0).lod(stone, null, 0.0, reach)
	if size.y > 1.0:
		kind.body(Vector3(size.x * 0.72, size.y * 0.7, size.z * 0.72))
