class_name Towers
extends RefCounted
## High-rise offices of the financial district (Aurora). Heights peak in the
## middle of the district so the skyline has a silhouette.

const DISTRICT_CENTER := Vector2(64.0, 896.0)


static func _floors(lot: Lot, random: RandomNumberGenerator, low: int, high: int) -> int:
	var at := Vector2(lot.xf.origin.x, lot.xf.origin.z)
	var near := 1.0 - clampf(at.distance_to(DISTRICT_CENTER) / 560.0, 0.0, 1.0)
	return int(lerpf(low, high, near * 0.75 + random.randf() * 0.35))


## Glass shaft on a stone podium, stepping back once or twice, lit crown.
static func glass(lot: Lot, sink: BuildSink) -> void:
	var random := lot.rng()
	var room := random.randf_range(4.0, 7.0)
	var floors := _floors(lot, random, 16, 42)
	var floor_h := 3.9
	var base_w := lot.width - 4.0
	var base_d := lot.depth - room - 2.0
	var stone: Color = [Color("#8E8A83"), Color("#C8BFAE"), Color("#565B5E")][lot.look % 3]
	var podium_h := _podium(lot, sink, Vector2(base_w, base_d), room, stone, random)
	var skin: StringName = [&"curtain_blue", &"curtain_dark", &"curtain_sea"][lot.look % 3]
	var tone: Color = [Color("#A9B7BE"), Color("#3E474C"), Color("#B9CDC8")][lot.look % 3]
	var w := base_w * random.randf_range(0.7, 0.84)
	var d := base_d * random.randf_range(0.7, 0.84)
	var y := podium_h
	var steps := 1 + int(floors > 22) + int(floors > 32)
	var left := floors
	var shell: Shell
	for step in steps:
		var count := left if step == steps - 1 else int(left * random.randf_range(0.5, 0.65))
		left -= count
		shell = Shell.create(sink, lot.xf, w, d, -room - base_d * 0.5)
		shell.dress(Mat.METAL, tone, lot.random_seed + step, 1.55).look(skin, skin)
		var top := shell.storeys(y, count, floor_h)
		shell.solid(y, top)
		if sink.is_near:
			_fins(sink, shell, y, top, tone.lightened(0.25), lot.look)
		shell.flat_roof(top, 1.4, Color("#6F7376"), tone)
		y = top
		w *= random.randf_range(0.72, 0.86)
		d *= random.randf_range(0.72, 0.86)
	_crown(lot, sink, shell, y, tone, random)


## Deep stone grid with recessed windows; the corners stay solid.
static func grid(lot: Lot, sink: BuildSink) -> void:
	var random := lot.rng()
	var room := random.randf_range(3.5, 6.0)
	var floors := _floors(lot, random, 12, 30)
	var floor_h := 3.7
	var base_w := lot.width - 4.0
	var base_d := lot.depth - room - 2.0
	var stone: Color = [Color("#D8CDB9"), Color("#B9B2A6"), Color("#A9775A")][lot.look % 3]
	var podium_h := _podium(lot, sink, Vector2(base_w, base_d), room, stone.darkened(0.2), random)
	var w := base_w * random.randf_range(0.72, 0.9)
	var d := base_d * random.randf_range(0.72, 0.9)
	var shell := Shell.create(sink, lot.xf, w, d, -room - base_d * 0.5)
	shell.dress(Mat.ASHLAR if lot.look % 2 == 0 else Mat.CONCRETE, stone, lot.random_seed, 3.2)
	shell.look(&"office_grid", &"office_grid")
	var top := shell.storeys(podium_h, floors, floor_h)
	shell.solid(podium_h, top)
	shell.flat_roof(top, 2.2, Color("#77756F"), stone)
	if sink.is_near:
		for index in 4:
			var frame := shell.side(index)
			var half := shell.side_width(index) * 0.5
			var batch := sink.paint(stone.lightened(0.12), Mat.CONCRETE)
			var count := shell.cells(index)
			for i in range(0, count + 1, 2):
				var x := -half + half * 2.0 * i / count
				ShapeKit.span(
					batch,
					frame,
					Vector3(x - 0.28, podium_h, 0.0),
					Vector3(x + 0.28, top + 2.2, 0.55),
					DetailKit.F | DetailKit.LR
				)
			DetailKit.cornice(batch, frame, -half, half, top + 0.6, 0.9, 1.2)
	_crown(lot, sink, shell, top, stone, random)


## Slim slab with ribbon windows and sun shades on every floor.
static func slab(lot: Lot, sink: BuildSink) -> void:
	var random := lot.rng()
	var room := random.randf_range(4.0, 7.0)
	var floors := _floors(lot, random, 12, 26)
	var floor_h := 3.6
	var base_w := lot.width - 4.0
	var base_d := lot.depth - room - 2.0
	var tone: Color = [Color("#E8E4DA"), Color("#C9D2D2"), Color("#D9C6A8")][lot.look % 3]
	var podium_h := _podium(lot, sink, Vector2(base_w, base_d), room, Color("#A8A093"), random)
	var w := base_w * 0.92
	var d := minf(base_d * 0.55, 19.0)
	var shell := Shell.create(sink, lot.xf, w, d, -room - 2.0 - d * 0.5)
	shell.dress(Mat.PANEL, tone, lot.random_seed, 3.2).look(&"ribbon", &"blind", &"ribbon")
	var top := shell.storeys(podium_h, floors, floor_h)
	shell.solid(podium_h, top)
	shell.flat_roof(top, 1.6, Color("#7C7A75"), tone)
	if sink.is_near:
		var accent := Mat.pick([Mat.RUST_RED, Mat.SEA, Color("#C79A3A"), Mat.STEEL], random)
		for index: int in [0, 2]:
			var frame := shell.side(index)
			var batch := sink.paint(tone.lightened(0.1), Mat.PANEL)
			for level in floors:
				var at := podium_h + level * floor_h
				ShapeKit.span(
					batch,
					frame,
					Vector3(-w * 0.5, at + floor_h - 0.5, 0.0),
					Vector3(w * 0.5, at + floor_h - 0.34, 0.9),
					DetailKit.OPEN_SIDES
				)
			var stripe := sink.paint(accent, Mat.PAINT, 110)
			ShapeKit.span(
				stripe,
				frame,
				Vector3(w * 0.32, podium_h, 0.0),
				Vector3(w * 0.32 + 2.4, top + 3.0, 1.1),
				ShapeKit.ALL & ~ShapeKit.BACK
			)
	_crown(lot, sink, shell, top, tone, random)


## Stone base with a tall glazed lobby, canopy, name and a small plaza.
static func _podium(
	lot: Lot,
	sink: BuildSink,
	size: Vector2,
	room: float,
	stone: Color,
	random: RandomNumberGenerator
) -> float:
	var levels := random.randi_range(1, 2)
	var lobby_h := 6.4
	var shell := Shell.create(sink, lot.xf, size.x, size.y, -room - size.y * 0.5)
	shell.dress(Mat.ASHLAR, stone, lot.random_seed + 31, 4.2).look(&"lobby", &"lobby", &"roller")
	var y := shell.storeys(0.0, 1, lobby_h, true)
	shell.look(&"office_grid", &"office_grid")
	y = shell.storeys(y, levels, 4.2)
	shell.solid(0.0, y)
	shell.flat_roof(y, 1.1, Color("#A7A297"), stone, Mat.TERRAZZO)
	Gardens.forecourt(lot, sink, room, random)
	if not sink.is_near:
		return y
	var front := shell.side(0)
	var half := size.x * 0.5
	var trim := sink.paint(stone.lightened(0.15), Mat.ASHLAR)
	for index in 4:
		DetailKit.cornice(
			trim,
			shell.side(index),
			-shell.side_width(index) * 0.5,
			shell.side_width(index) * 0.5,
			lobby_h - 0.3,
			0.5,
			0.5
		)
	var count := maxi(int(size.x / 8.4), 2)
	for i in count + 1:
		var x := -half + size.x * i / count
		ShapeKit.span(
			trim,
			front,
			Vector3(clampf(x - 0.45, -half, half - 0.9), 0.0, 0.0),
			Vector3(clampf(x + 0.45, -half + 0.9, half), lobby_h - 0.3, 0.45),
			DetailKit.F | DetailKit.LR
		)
	var name := SignTable.BUILDINGS[16 + random.randi() % 6]
	var steel := sink.paint(Color("#353B40"), Mat.METAL, 80, 170)
	ShapeKit.span(
		steel, front, Vector3(-4.0, 3.9, 0.0), Vector3(4.0, 4.15, 3.2), DetailKit.OPEN_SIDES
	)
	ShapeKit.span(
		sink.paint(Color("#FFE7C2"), Mat.PAINT, 60, 0, 110),
		front,
		Vector3(-3.0, 3.86, 0.8),
		Vector3(3.0, 3.9, 2.4),
		DetailKit.OPEN_SIDES
	)
	SignKit.write(
		sink,
		front,
		Vector3(0.0, 4.75, 0.5),
		SignKit.fit(name, 0.85, size.x * 0.5),
		name,
		SignKit.Kind.LETTERS,
		Color("#F3EDE0"),
		Color.BLACK
	)
	sink.lamp(front * Vector3(0.0, 3.5, 1.8), Color(1.0, 0.9, 0.76), 11.0)
	return y


## Vertical blades in front of the glass, on every second mullion.
static func _fins(
	sink: BuildSink, shell: Shell, y0: float, y1: float, color: Color, look: int
) -> void:
	var reach := 0.38 if look % 2 == 0 else 0.22
	var stride := 2 if look % 2 == 0 else 4
	for index in 4:
		var frame := shell.side(index)
		var count := shell.cells(index)
		var width := shell.side_width(index)
		var batch := sink.paint(color, Mat.METAL, 80, 180)
		for i in range(0, count + 1, stride):
			var x := -width * 0.5 + width * i / count
			ShapeKit.span(
				batch,
				frame,
				Vector3(x - 0.06, y0, 0.0),
				Vector3(x + 0.06, y1 + 0.8, reach),
				DetailKit.F | DetailKit.LR
			)
		if look % 3 == 1:
			var levels := int((y1 - y0) / 11.7)
			for k in levels:
				var at := y0 + (k + 1) * 11.7
				ShapeKit.span(
					batch,
					frame,
					Vector3(-width * 0.5, at - 0.25, 0.0),
					Vector3(width * 0.5, at + 0.25, 0.45),
					DetailKit.OPEN_SIDES
				)


## Plant room, mast or helipad on top.
static func _crown(
	lot: Lot, sink: BuildSink, shell: Shell, y: float, tone: Color, random: RandomNumberGenerator
) -> void:
	var roof := shell.xf.translated_local(Vector3(0.0, y, 0.0))
	var size := Vector3(shell.width * 0.55, random.randf_range(4.0, 7.5), shell.depth * 0.5)
	if sink.is_base:
		ShapeKit.box(sink.paint(tone.darkened(0.25), Mat.SLATS, 110, 80), roof, size)
		if lot.look % 2 == 0 and not sink.is_far:
			var mast := sink.paint(Mat.METAL_LIGHT, Mat.METAL, 100, 160)
			var foot := roof.translated_local(Vector3(0.0, size.y, 0.0))
			ShapeKit.cylinder(mast, foot, 0.35, 0.08, 14.0, 6)
			var beacon := sink.paint(Color("#FF3B2F"), Mat.PAINT, 60, 0, 126)
			ShapeKit.box(
				beacon, foot.translated_local(Vector3(0.0, 14.0, 0.0)), Vector3(0.5, 0.5, 0.5)
			)
	sink.block(roof, size)
	if not sink.is_near:
		return
	RoofDetails.scatter(sink, roof, Vector2(shell.width, shell.depth), random, 0.9)
	if lot.look % 2 == 1:
		var pad := roof.translated_local(Vector3(0.0, size.y, 0.0))
		ShapeKit.cylinder(sink.paint(Color("#8A8F90"), Mat.CONCRETE), pad, 5.0, 5.4, 0.7, 20)
