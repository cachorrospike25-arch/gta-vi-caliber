class_name KioskKit
extends RefCounted
## Small street buildings: bus shelters, news stands, beach kiosks and
## lifeguard posts. Frame: middle of the footprint, +z toward the customers.

const FRAME_TONE := Color("#3A4348")


static func bus_stop(sink: BuildSink, at: Transform3D, look: int) -> void:
	if not sink.is_near:
		return
	var steel := sink.paint(FRAME_TONE, Mat.METAL, 110, 100)
	for x: float in [-2.0, 2.0]:
		ShapeKit.box(steel, at.translated_local(Vector3(x, 0, -0.6)), Vector3(0.1, 2.5, 0.1))
	ShapeKit.box(
		steel, at.translated_local(Vector3(0, 2.5, -0.05)), Vector3(4.4, 0.1, 1.6), ShapeKit.ALL
	)
	var glow := sink.paint(Color("#F4F1E4"), Mat.PAINT | Mat.DRY, 90, 0, 90)
	ShapeKit.box(
		glow, at.translated_local(Vector3(0, 2.46, 0.1)), Vector3(3.6, 0.03, 0.12), ShapeKit.ALL
	)
	var wood := sink.paint(Color("#A9764A"), Mat.PLANKS)
	ShapeKit.box(
		wood, at.translated_local(Vector3(-0.4, 0.42, -0.4)), Vector3(2.4, 0.06, 0.4), ShapeKit.ALL
	)
	for x: float in [-1.3, 0.5]:
		ShapeKit.box(
			sink.paint(FRAME_TONE, Mat.METAL, 110, 100),
			at.translated_local(Vector3(x, 0, -0.4)),
			Vector3(0.08, 0.42, 0.3)
		)
	var pane := sink.pane(Color(0.62, 0.74, 0.76, 0.28))
	ShapeKit.box(
		pane, at.translated_local(Vector3(0, 0.3, -0.62)), Vector3(3.9, 2.0, 0.03), ShapeKit.ALL
	)
	# Poster case at the end: an invented advert.
	var tones: Array[Color] = [
		Color("#2E7F8C"), Color("#C6552F"), Color("#5B7F3E"), Color("#7A4E86")
	]
	ShapeKit.box(
		sink.paint(FRAME_TONE, Mat.METAL, 110, 100),
		at.translated_local(Vector3(2.0, 0.25, 0.1)),
		Vector3(0.12, 2.05, 1.1),
		ShapeKit.ALL
	)
	for face: float in [-1.0, 1.0]:
		var side := (
			at
			* Transform3D(Basis(Vector3.UP, face * PI * 0.5), Vector3(2.0 + 0.063 * face, 0, 0.1))
		)
		var poster := sink.paint(tones[look % 4], Mat.PAINT | Mat.DRY, 90, 0, 70)
		ShapeKit.panel(poster, side, -0.46, 0.46, 0.38, 2.16)
		var shop: String = SignTable.SHOPS[(look * 5 + 3) % SignTable.SHOPS.size()]
		var high := SignKit.fit(shop, 0.24, 0.84)
		SignKit.write(
			sink,
			side,
			Vector3(0, 1.7, 0.012),
			high,
			shop,
			SignKit.Kind.BACKLIT,
			Mat.IVORY,
			tones[look % 4]
		)
	var post := sink.paint(FRAME_TONE, Mat.METAL, 110, 100)
	ShapeKit.box(post, at.translated_local(Vector3(-2.7, 0, 0.5)), Vector3(0.07, 2.7, 0.07))
	for face: float in [0.0, PI]:
		var plate := at * Transform3D(Basis(Vector3.UP, PI * 0.5 + face), Vector3(-2.7, 2.45, 0.5))
		SignKit.write(
			sink,
			plate,
			Vector3(0, 0, 0.045),
			0.3,
			"ÔNIBUS",
			SignKit.Kind.BACKLIT,
			Mat.IVORY,
			Color("#1F5E86")
		)
	sink.block(at.translated_local(Vector3(0, 0, -0.62)), Vector3(4.0, 2.5, 0.1))
	sink.block(at.translated_local(Vector3(2.0, 0, 0.1)), Vector3(0.14, 2.3, 1.1))
	sink.lamp(at * Vector3(0, 2.3, 0.2), Color(0.95, 0.95, 0.88), 6.0)
	for x: float in [-1.0, 0.2]:
		sink.slot(
			&"", &"seat", at.translated_local(Vector3(x, 0, -0.35)).rotated_local(Vector3.UP, PI)
		)


static func news_stand(sink: BuildSink, at: Transform3D) -> void:
	if not sink.is_near:
		return
	var tone := Color("#2B6E63")
	var wall := sink.paint(tone, Mat.PAINT, 120)
	ShapeKit.box(wall, at.translated_local(Vector3(0, 0, -0.35)), Vector3(3.4, 2.6, 1.3))
	ShapeKit.box(
		wall, at.translated_local(Vector3(0, 2.6, -0.05)), Vector3(3.8, 0.12, 2.2), ShapeKit.ALL
	)
	var racks := sink.paint(Color.WHITE, Mat.BOOKS | Mat.DRY, 0, 0, 60)
	ShapeKit.panel(racks, at, -1.5, 0.1, 0.45, 2.1, 0.31)
	ShapeKit.panel(
		sink.paint(Color.WHITE, Mat.GOODS | Mat.DRY, 0, 0, 60), at, 0.3, 1.5, 0.95, 2.1, 0.31
	)
	ShapeKit.box(
		sink.paint(tone.darkened(0.25), Mat.PAINT, 120),
		at.translated_local(Vector3(0.9, 0, 0.42)),
		Vector3(1.4, 0.95, 0.3)
	)
	SignKit.write(
		sink,
		at,
		Vector3(0, 2.38, 0.32),
		0.3,
		"JORNAIS E REVISTAS",
		SignKit.Kind.BACKLIT,
		Mat.IVORY,
		tone
	)
	sink.block(at.translated_local(Vector3(0, 0, -0.3)), Vector3(3.4, 2.7, 1.4))
	sink.lamp(at * Vector3(0, 2.3, 0.9), Color(1.0, 0.88, 0.68), 7.0)


## Beach kiosk with a counter on the sea side, stools and a thatched roof.
static func beach_kiosk(sink: BuildSink, at: Transform3D, look: int) -> void:
	var tones: Array[Color] = [
		Color("#3F8FA0"), Color("#D9763E"), Color("#E0B04A"), Color("#5E9C74")
	]
	if sink.is_base:
		ShapeKit.box(sink.paint(tones[look % 4], Mat.PLANKS), at, Vector3(4.0, 1.05, 3.0))
		ShapeKit.box(
			sink.paint(Color("#EFE6D2"), Mat.PLANKS),
			at.translated_local(Vector3(0, 0, -1.35)),
			Vector3(4.0, 2.5, 0.3)
		)
		RoofKit.hip(
			sink.paint(Color("#D9C08A"), Mat.THATCH),
			at.translated_local(Vector3(0, 2.5, 0)),
			Vector2(6.0, 5.0),
			0.62
		)
	if not sink.is_near:
		return
	for x: float in [-1.9, 1.9]:
		ShapeKit.box(
			sink.paint(Mat.WOOD_DARK, Mat.PLANKS),
			at.translated_local(Vector3(x, 0, 1.4)),
			Vector3(0.14, 2.6, 0.14)
		)
	ShapeKit.box(
		sink.paint(Mat.WOOD_LIGHT, Mat.PLANKS),
		at.translated_local(Vector3(0, 1.05, 0.1)),
		Vector3(4.4, 0.08, 3.5),
		ShapeKit.ALL
	)
	ShapeKit.panel(
		sink.paint(Color.WHITE, Mat.GOODS | Mat.DRY, 0, 0, 70), at, -1.7, 1.7, 1.2, 2.2, -1.19
	)
	SignKit.board(
		sink,
		at,
		Vector3(0, 2.32, 1.62),
		0.42,
		"ÁGUA DE COCO" if look % 2 == 0 else "SUCOS",
		SignKit.Kind.PAINTED,
		Mat.IVORY,
		tones[(look + 1) % 4]
	)
	for i in 4:
		var stool := at.translated_local(Vector3(-1.5 + i, 0, 2.25))
		ShapeKit.cylinder(sink.paint(FRAME_TONE, Mat.METAL, 110, 90), stool, 0.05, 0.04, 0.7, 6)
		ShapeKit.cylinder(
			sink.paint(Mat.WOOD_LIGHT, Mat.PLANKS),
			stool.translated_local(Vector3(0, 0.7, 0)),
			0.18,
			0.18,
			0.05,
			10
		)
	sink.block(at, Vector3(4.4, 1.1, 3.4))
	sink.block(at.translated_local(Vector3(0, 2.5, 0)), Vector3(4.6, 0.8, 4.0))
	sink.lamp(at * Vector3(0, 2.3, 1.2), Color(1.0, 0.82, 0.56), 9.0)
	sink.slot(
		&"", &"counter", at.translated_local(Vector3(0, 0, -0.4)).rotated_local(Vector3.UP, PI)
	)


## Raised lifeguard hut on the sand, looking at the sea (+z).
static func lifeguard(sink: BuildSink, at: Transform3D) -> void:
	if not sink.is_base and not sink.is_near:
		return
	if sink.is_base:
		var red := sink.paint(Color("#D8452F"), Mat.PLANKS)
		ShapeKit.box(
			red, at.translated_local(Vector3(0, 2.0, -0.3)), Vector3(2.4, 1.1, 2.0), ShapeKit.ALL
		)
		ShapeKit.box(
			sink.paint(Mat.IVORY, Mat.PLANKS),
			at.translated_local(Vector3(0, 4.1, 0)),
			Vector3(3.2, 0.14, 3.0),
			ShapeKit.ALL
		)
		var wood := sink.paint(Mat.WOOD_LIGHT, Mat.PLANKS)
		for x: float in [-1.1, 1.1]:
			for z: float in [-1.2, 1.2]:
				ShapeKit.box(
					wood, at.translated_local(Vector3(x, -0.5, z)), Vector3(0.16, 4.6, 0.16)
				)
		ShapeKit.box(
			wood, at.translated_local(Vector3(0, 1.9, 0.2)), Vector3(3.0, 0.12, 3.2), ShapeKit.ALL
		)
	if sink.is_near:
		ShapeKit.stairs(
			sink.paint(Mat.WOOD_LIGHT, Mat.PLANKS),
			at.translated_local(Vector3(0, 0, -1.4) + Vector3(0, 0, 0)).rotated_local(
				Vector3.UP, PI
			),
			0.9,
			0.25,
			0.28,
			8
		)
		SignKit.write(
			sink,
			at,
			Vector3(0, 2.6, 0.72),
			0.36,
			"SALVA-VIDAS",
			SignKit.Kind.PAINTED,
			Mat.IVORY,
			Color("#D8452F")
		)
		sink.block(at.translated_local(Vector3(0, 1.9, 0)), Vector3(3.0, 1.2, 3.0))
		sink.ramp(at.rotated_local(Vector3.UP, PI), Vector3(-0.5, 0.0, 1.4), Vector3(0.5, 2.0, 3.7))
