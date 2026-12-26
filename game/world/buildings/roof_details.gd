class_name RoofDetails
extends RefCounted
## Equipment on flat roofs: tanks, stair heads, air conditioning, aerials,
## solar panels. `at` frames stand on the roof surface.

const SIDES := ShapeKit.NO_BOTTOM


## Fills a flat roof of the given size with believable clutter.
static func scatter(
	sink: BuildSink, at: Transform3D, size: Vector2, random: RandomNumberGenerator, wealth: float
) -> void:
	var w := size.x * 0.5 - 1.2
	var d := size.y * 0.5 - 1.2
	if w < 1.0 or d < 1.0:
		return
	var spots := maxi(int(size.x * size.y / 42.0), 2)
	for i in mini(spots, 9):
		var spot := at.translated_local(
			Vector3(random.randf_range(-w, w), 0.0, random.randf_range(-d, d))
		)
		match random.randi() % 6:
			0, 1:
				air_box(sink, spot, random)
			2:
				vent(sink, spot)
			3:
				if wealth > 0.5:
					solar(sink, spot, mini(2 + random.randi() % 4, int(w)))
				else:
					plastic_tank(sink, spot)
			4:
				dish(sink, spot, random.randf_range(-0.6, 0.6))
			5:
				vent(sink, spot)
	aerial(sink, at.translated_local(Vector3(w * 0.7, 0.0, -d * 0.6)), 3.0 + random.randf() * 3.0)


static func air_box(sink: BuildSink, at: Transform3D, random: RandomNumberGenerator) -> void:
	var size := Vector3(random.randf_range(1.2, 2.6), random.randf_range(0.9, 1.5), 1.2)
	ShapeKit.box(sink.paint(Color("#C9CCC9"), Mat.SLATS, 120, 60), at, size)
	var top := at.translated_local(Vector3(0.0, size.y + 0.02, 0.0))
	ShapeKit.cylinder(sink.paint(Color("#33383A"), Mat.METAL, 120, 100), top, 0.42, 0.42, 0.12, 10)


static func vent(sink: BuildSink, at: Transform3D) -> void:
	var batch := sink.paint(Mat.METAL_LIGHT, Mat.METAL, 100, 160)
	ShapeKit.cylinder(batch, at, 0.16, 0.16, 0.8, 8, false)
	ShapeKit.cylinder(batch, at.translated_local(Vector3(0.0, 0.8, 0.0)), 0.3, 0.06, 0.25, 8, true)


static func plastic_tank(sink: BuildSink, at: Transform3D) -> void:
	var stand := sink.paint(Mat.CONCRETE_GRAY, Mat.CONCRETE)
	ShapeKit.box(stand, at, Vector3(1.6, 0.3, 1.6))
	var body := sink.paint(Color("#3E76A8"), Mat.PAINT, 100)
	var base := at.translated_local(Vector3(0.0, 0.3, 0.0))
	ShapeKit.cylinder(body, base, 0.6, 0.72, 1.0, 12, false)
	body.color = Color("#4F8ABB")
	ShapeKit.cylinder(body, base.translated_local(Vector3(0.0, 1.0, 0.0)), 0.76, 0.2, 0.25, 12)


## Concrete water tower box with its legs hidden: the classic roof block.
static func tank_block(
	sink: BuildSink, at: Transform3D, size: Vector3, color: Color, skin: int
) -> void:
	ShapeKit.box(sink.paint(color, skin), at, size)
	var cap := at.translated_local(Vector3(0.0, size.y, 0.0))
	ShapeKit.box(
		sink.paint(color.darkened(0.15), Mat.CONCRETE),
		cap,
		Vector3(size.x + 0.3, 0.18, size.z + 0.3),
		ShapeKit.ALL
	)


static func dish(sink: BuildSink, at: Transform3D, yaw: float) -> void:
	var batch := sink.paint(Color("#D8D8D4"), Mat.PAINT, 100)
	ShapeKit.cylinder(batch, at, 0.035, 0.035, 0.9, 5, false)
	var head := at.translated_local(Vector3(0.0, 0.95, 0.0))
	head.basis = head.basis * Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, 0.9)
	ShapeKit.lathe(
		batch,
		head,
		PackedVector2Array([Vector2(0.02, 0.0), Vector2(0.3, 0.05), Vector2(0.46, 0.14)]),
		12
	)
	batch.color = Color("#B9BBB8")
	ShapeKit.lathe(
		batch,
		head,
		PackedVector2Array([Vector2(0.46, 0.15), Vector2(0.3, 0.06), Vector2(0.02, 0.01)]),
		12
	)


static func aerial(sink: BuildSink, at: Transform3D, height: float) -> void:
	var batch := sink.paint(Mat.METAL_LIGHT, Mat.METAL, 110, 170)
	ShapeKit.cylinder(batch, at, 0.03, 0.02, height, 5, false)
	for i in 4:
		var y := height * 0.72 + i * 0.22
		var half := 0.55 - i * 0.08
		ShapeKit.beam(batch, at * Vector3(-half, y, 0.0), at * Vector3(half, y, 0.0), 0.02, 0.02)


static func solar(sink: BuildSink, at: Transform3D, count: int) -> void:
	for i in count:
		var base := at.translated_local(Vector3((i - (count - 1) * 0.5) * 1.05, 0.35, 0.0))
		base.basis = base.basis * Basis(Vector3.RIGHT, 0.35)
		ShapeKit.box(
			sink.paint(Color.WHITE, Mat.SOLAR, 40), base, Vector3(1.0, 0.05, 1.7), ShapeKit.ALL
		)


## Stair and lift head with a door.
static func stair_head(
	sink: BuildSink, at: Transform3D, size: Vector3, color: Color, skin: int
) -> void:
	ShapeKit.box(sink.paint(color, skin), at, size)
	var top := at.translated_local(Vector3(0.0, size.y, 0.0))
	ShapeKit.box(
		sink.paint(color.darkened(0.2), Mat.CONCRETE),
		top,
		Vector3(size.x + 0.4, 0.15, size.z + 0.4),
		ShapeKit.ALL
	)
