class_name Shopfront
extends RefCounted
## Near-level parts of a shop's ground floor: pillars, fascia with its name,
## awning, door frame, lamps. The glazing itself is a facade style.


static func add(
	sink: BuildSink,
	frame: Transform3D,
	x0: float,
	x1: float,
	height: float,
	random: RandomNumberGenerator,
	text: String = ""
) -> void:
	if not sink.is_near:
		return
	var width := x1 - x0
	var name := text
	if name.is_empty():
		name = SignTable.SHOPS[random.randi() % SignTable.SHOPS.size()]
	var look := random.randi()
	var board := SignKit.BOARDS[look % SignKit.BOARDS.size()]
	var ink := SignKit.INKS[(look >> 4) % 3]
	var stone := sink.paint(Color("#6E6A63").lightened(random.randf() * 0.4), Mat.ASHLAR)
	for x: float in [x0, x1 - 0.32]:
		ShapeKit.span(
			stone,
			frame,
			Vector3(x, 0.0, 0.0),
			Vector3(x + 0.32, height - 0.05, 0.1),
			DetailKit.F | DetailKit.LR
		)
	var fascia_low := height - 0.92
	var fascia := sink.paint(board, Mat.PAINT, 120)
	ShapeKit.span(
		fascia,
		frame,
		Vector3(x0 + 0.02, fascia_low, 0.0),
		Vector3(x1 - 0.02, height - 0.1, 0.16),
		DetailKit.OPEN_SIDES
	)
	var high := SignKit.fit(name, 0.62, width * 0.86)
	var kind: SignKit.Kind = [
		SignKit.Kind.PAINTED, SignKit.Kind.BACKLIT, SignKit.Kind.LETTERS, SignKit.Kind.NEON
	][(look >> 8) % 4]
	SignKit.write(
		sink,
		frame,
		Vector3((x0 + x1) * 0.5, fascia_low + 0.41, 0.175),
		high,
		name,
		kind,
		ink,
		board
	)
	var has_awning := random.randf() < 0.55
	if has_awning:
		var color := Mat.pick(Mat.AWNINGS, random)
		var stripe := Color("#EFE8D8") if random.randf() < 0.6 else color.lightened(0.12)
		DetailKit.awning(
			sink,
			frame,
			x0 + 0.15,
			x1 - 0.15,
			fascia_low,
			random.randf_range(1.1, 1.7),
			color,
			stripe
		)
	else:
		var lamps := maxi(int(width / 2.6), 1)
		for i in lamps:
			_spot(sink, frame, x0 + width * (i + 0.5) / lamps, height - 0.02)
	if random.randf() < 0.45:
		SignKit.blade(
			sink,
			frame,
			x0 + 0.16 if look % 2 == 0 else x1 - 0.16,
			height + 0.35,
			0.42,
			name,
			look >> 3
		)
	_entrance(sink, frame, x0, x1, fascia_low, random)
	sink.lamp(frame * Vector3((x0 + x1) * 0.5, 2.6, 1.0), Color(1.0, 0.84, 0.62), 7.0)


## Small bracket spotlight that shines on the fascia.
static func _spot(sink: BuildSink, frame: Transform3D, x: float, y: float) -> void:
	var metal := sink.paint(Mat.METAL_DARK, Mat.METAL, 100, 150)
	ShapeKit.beam(metal, frame * Vector3(x, y, 0.0), frame * Vector3(x, y + 0.16, 0.55), 0.03, 0.03)
	var bulb := sink.paint(Color("#FFE2B4"), Mat.PAINT, 60, 0, 120)
	ShapeKit.span(
		bulb,
		frame,
		Vector3(x - 0.09, y + 0.02, 0.45),
		Vector3(x + 0.09, y + 0.14, 0.64),
		DetailKit.OPEN_SIDES
	)


## Recessed glass door between metal posts, and a stone sill along the shop.
static func _entrance(
	sink: BuildSink,
	frame: Transform3D,
	x0: float,
	x1: float,
	top: float,
	random: RandomNumberGenerator
) -> void:
	var x := lerpf(x0 + 1.0, x1 - 1.0, random.randf_range(0.25, 0.75))
	var metal := sink.paint(
		Color("#B8BCBC") if random.randf() < 0.5 else Mat.METAL_DARK, Mat.METAL, 90, 190
	)
	for side: float in [-0.62, 0.55]:
		ShapeKit.span(
			metal,
			frame,
			Vector3(x + side, 0.0, -0.02),
			Vector3(x + side + 0.07, minf(2.35, top), 0.06),
			DetailKit.F | DetailKit.LR
		)
	ShapeKit.span(
		metal,
		frame,
		Vector3(x - 0.62, 2.25, -0.02),
		Vector3(x + 0.62, 2.33, 0.06),
		DetailKit.OPEN_SIDES
	)
	ShapeKit.span(
		metal,
		frame,
		Vector3(x + 0.34, 0.8, 0.02),
		Vector3(x + 0.38, 1.3, 0.09),
		DetailKit.F | DetailKit.LR
	)
	var glass := sink.pane(Color(0.6, 0.72, 0.72, 0.25))
	ShapeKit.panel(glass, frame, x - 0.55, x + 0.55, 0.02, 2.25, 0.03)
	var sill := sink.paint(Color("#8B867C"), Mat.ASHLAR)
	ShapeKit.span(
		sill,
		frame,
		Vector3(x0 + 0.32, 0.0, 0.0),
		Vector3(x - 0.62, 0.3, 0.07),
		DetailKit.F | DetailKit.T
	)
	ShapeKit.span(
		sill,
		frame,
		Vector3(x + 0.62, 0.0, 0.0),
		Vector3(x1 - 0.32, 0.3, 0.07),
		DetailKit.F | DetailKit.T
	)
