class_name Houses
extends RefCounted
## Detached homes: suburb, seafront villas, fishing huts, farm and mountain
## houses.


## Suburban house: tiled roof, porch, carport, front garden with low wall.
static func suburban(lot: Lot, sink: BuildSink) -> void:
	var random := lot.rng()
	var floors := 1 + int(random.randf() < 0.42)
	var floor_h := 3.05
	var mirror := 1.0 if lot.look % 2 == 0 else -1.0
	var room := random.randf_range(5.0, 7.5)
	var width := lot.width - random.randf_range(4.6, 5.4)
	var depth := random.randf_range(9.5, 13.0)
	var color := Mat.vary(Mat.WARM_WALLS[(lot.look + random.randi() % 4) % 8], random)
	if random.randf() < 0.3:
		color = Mat.vary(Mat.COOL_WALLS[(lot.look + random.randi() % 3) % 7], random)
	var shift := mirror * (lot.width - width) * 0.5 - mirror * 0.9
	var shell := Shell.create(sink, lot.xf, width, depth, -room - depth * 0.5, shift)
	shell.dress(Mat.STUCCO, color, lot.random_seed, 3.0)
	shell.look([&"home", &"home_wide", &"timber"][lot.look % 3], &"home_small", &"home")
	var y := shell.storeys(0.0, floors, floor_h, true)
	shell.solid(0.0, y)
	var tiles := Mat.vary(Mat.pick(Mat.ROOF_TILES, random), random)
	if lot.look % 3 == 0:
		shell.hip_roof(y, 0.5, tiles, Mat.ROOF_TILE, 0.7)
	else:
		shell.gable_roof(y, 0.52, tiles, Mat.ROOF_TILE, 0.7)
	var door_x := shift - mirror * width * 0.22
	var drive_x := -mirror * (lot.width * 0.5 - 1.9)
	# Porch: a lean-to on posts across part of the front.
	var front := shell.side(0)
	var porch_w := width * 0.55
	var porch := front.translated_local(Vector3(-mirror * width * 0.2, 2.45, 1.25))
	if sink.is_base:
		RoofKit.shed(sink.paint(tiles, Mat.ROOF_TILE), porch, Vector2(porch_w, 2.5), 0.75, 0.25)
		# Carport beside the house.
		var car := lot.xf.translated_local(Vector3(drive_x, 0.0, -room - 3.0))
		ShapeKit.block(
			sink.paint(color.darkened(0.2), Mat.CONCRETE),
			car,
			Vector3(0.0, 2.55, 0.0),
			Vector3(3.3, 0.16, 6.2),
			ShapeKit.ALL
		)
	Gardens.front(lot, sink, room, door_x, drive_x, lot.look + 1)
	_back_garden(lot, sink, room + depth)
	Gardens.side_walls(lot, sink, -room, color.darkened(0.12))
	if not sink.is_near:
		return
	var trim := Color("#F4EFE2")
	for i in 3:
		var x := -mirror * width * 0.2 + porch_w * (i - 1) * 0.46
		ShapeKit.span(
			sink.paint(trim, Mat.WOOD_FLOOR if lot.look % 3 == 2 else Mat.STUCCO),
			front,
			Vector3(x - 0.09, 0.0, 2.2),
			Vector3(x + 0.09, 2.5, 2.38),
			DetailKit.F | DetailKit.LR | ShapeKit.BACK
		)
	ShapeKit.span(
		sink.paint(Color("#B9785A"), Mat.TILE),
		front,
		Vector3(-mirror * width * 0.2 - porch_w * 0.5, 0.0, 0.0),
		Vector3(-mirror * width * 0.2 + porch_w * 0.5, 0.12, 2.5),
		DetailKit.F | DetailKit.LR | DetailKit.T
	)
	DetailKit.door(sink, front, door_x - shift, 1.0, 2.15, Mat.pick(Mat.AWNINGS, random))
	_window_trims(sink, shell, floors, floor_h, trim, door_x - shift)
	for x: float in [-1.45, 1.45]:
		ShapeKit.span(
			sink.paint(trim, Mat.STUCCO),
			lot.xf,
			Vector3(drive_x + x - 0.1, 0.0, -room - 0.3),
			Vector3(drive_x + x + 0.1, 2.5, -room - 0.1),
			ShapeKit.SIDES
		)
	RoofDetails.aerial(
		sink, shell.xf.translated_local(Vector3(width * 0.25, y + 0.7, -depth * 0.2)), 2.4
	)
	if random.randf() < 0.5:
		RoofDetails.solar(
			sink,
			shell.xf.translated_local(Vector3(-width * 0.2, y + depth * 0.13, depth * 0.22)),
			3
		)
	sink.prop(&"mailbox", lot.xf.translated_local(Vector3(door_x + mirror * 1.1, 0.0, 0.05)))


## Seafront villa: stacked white boxes, wide glass, pool and palms.
static func villa(lot: Lot, sink: BuildSink) -> void:
	var random := lot.rng()
	var mirror := 1.0 if lot.look % 2 == 0 else -1.0
	var room := random.randf_range(10.0, 13.0)
	var white := Mat.vary(
		[Color("#F4F1EA"), Color("#E8DFCF"), Color("#DADDDC")][lot.look % 3], random, 0.02
	)
	var stone: int = [Mat.RUBBLE, Mat.ASHLAR, Mat.PLANKS][random.randi() % 3]
	var w := minf(lot.width * 0.52, 24.0)
	var d := random.randf_range(11.0, 14.0)
	var x := mirror * (lot.width * 0.5 - w * 0.5 - 4.0)
	var low := Shell.create(sink, lot.xf, w, d, -room - d * 0.5, x)
	low.dress(Mat.STUCCO, white, lot.random_seed, 4.2).look(&"villa", &"home_wide", &"villa")
	var y := low.storeys(0.0, 1, 3.5, true)
	low.solid(0.0, y)
	low.flat_roof(y, 0.35, Color("#CFCABF"), white, Mat.TERRAZZO)
	var up_w := w * random.randf_range(0.62, 0.8)
	var shift := x - mirror * (w - up_w) * 0.5 - mirror * 1.4
	var up := Shell.create(sink, lot.xf, up_w, d * 0.8, -room - d * 0.4 + 1.6, shift)
	up.dress(stone if lot.look % 3 == 0 else Mat.STUCCO, white, lot.random_seed + 5, 3.8)
	up.look(&"villa", &"home_wide", &"home_wide")
	var top := up.storeys(y + 0.35, 1, 3.3)
	up.solid(y, top)
	if sink.is_base:
		for part: Array in [[low, y], [up, top]]:
			var shell: Shell = part[0]
			ShapeKit.box(
				sink.paint(white, Mat.STUCCO),
				shell.xf.translated_local(Vector3(0.0, part[1], 0.4)),
				Vector3(shell.width + 1.4, 0.34, shell.depth + 2.0),
				ShapeKit.ALL
			)
	var garage := Shell.create(
		sink, lot.xf, 7.0, 7.0, -room + 0.5 - 3.5, -mirror * (lot.width * 0.5 - 7.5)
	)
	garage.dress(stone, white, lot.random_seed + 7, 3.5).look(&"roller", &"blind")
	garage.storeys(0.0, 1, 3.0, true)
	garage.solid(0.0, 3.0)
	garage.flat_roof(3.0, 0.3, Color("#CFCABF"), white)
	var pool := lot.xf.translated_local(
		Vector3(-mirror * lot.width * 0.16, 0.0, -room - d * 0.5 - 1.0)
	)
	_pool(sink, pool, Vector2(random.randf_range(5.0, 7.0), random.randf_range(9.0, 12.0)))
	Gardens.front(
		lot,
		sink,
		room,
		x - mirror * w * 0.2,
		-mirror * (lot.width * 0.5 - 7.5),
		0 if lot.look % 2 == 0 else 2
	)
	for i in 5:
		var at := lot.xf.translated_local(
			Vector3(
				lerpf(-lot.width * 0.45, lot.width * 0.45, i / 4.0),
				0.0,
				-lot.depth + random.randf_range(2.0, 6.0)
			)
		)
		Gardens.plant(sink, at, Gardens.tree(&"luxury", random), random)
	Gardens.side_walls(lot, sink, 0.0, white)
	if not sink.is_near:
		return
	var front := low.side(0)
	DetailKit.door(sink, front, -mirror * w * 0.2, 1.6, 2.6, Color("#6B4A32"))
	var wall := sink.paint(Color.WHITE, stone)
	ShapeKit.span(
		wall,
		front,
		Vector3(-mirror * w * 0.2 + 1.2, 0.0, 0.0),
		Vector3(-mirror * w * 0.2 + 2.0, top + 0.6, 1.0),
		ShapeKit.ALL & ~ShapeKit.BOTTOM
	)
	DetailKit.railing(
		sink,
		up.side(0),
		-up_w * 0.5,
		up_w * 0.5,
		y + 0.35,
		1.3,
		DetailKit.Rail.GLASS,
		Mat.METAL_LIGHT
	)
	sink.lamp(front * Vector3(0.0, 3.0, 1.5), Color(1.0, 0.86, 0.66), 9.0)


## Fisherman's cottage: planks or bright plaster, veranda, boat in the yard.
static func fishing(lot: Lot, sink: BuildSink) -> void:
	var random := lot.rng()
	var room := random.randf_range(2.5, 4.5)
	var width := minf(lot.width - 1.6, random.randf_range(6.5, 9.5))
	var depth := random.randf_range(7.5, 10.5)
	var color := Mat.vary(Mat.VIVID_WALLS[(lot.look * 3 + random.randi() % 3) % 10], random)
	var timber := lot.look % 2 == 0
	var shell := Shell.create(sink, lot.xf, width, depth, -room - depth * 0.5)
	shell.dress(Mat.PLANKS if timber else Mat.STUCCO_WORN, color, lot.random_seed, 2.7)
	shell.look(&"blind", &"home_small", &"home")
	var cells := shell.cells()
	var door := random.randi() % cells
	for i in cells:
		shell.front_groups.append(
			[1, FacadeStyles.id(&"blind" if i == door else &"timber"), -1, color]
		)
	var y := shell.storeys(0.0, 1, 2.9, true)
	shell.solid(0.0, y)
	var tiles := Mat.vary(Mat.pick(Mat.ROOF_TILES, random), random)
	var roof := Mat.ROOF_TILE if random.randf() < 0.75 else Mat.THATCH
	shell.gable_roof(y, 0.6, tiles if roof == Mat.ROOF_TILE else Color("#E2CFA4"), roof, 0.45)
	var front := shell.side(0)
	if sink.is_base:
		var porch := front.translated_local(Vector3(0.0, 2.35, room * 0.32))
		RoofKit.shed(
			sink.paint(tiles, Mat.ROOF_TILE), porch, Vector2(width, room * 0.64), 0.55, 0.15
		)
	_back_garden(lot, sink, room + depth)
	if not sink.is_near:
		return
	for i in 3:
		var x := (i - 1) * (width * 0.5 - 0.15)
		ShapeKit.span(
			sink.paint(Color("#F2EDE0"), Mat.PLANKS),
			front,
			Vector3(x - 0.07, 0.0, room * 0.6),
			Vector3(x + 0.07, 2.35, room * 0.6 + 0.14),
			ShapeKit.SIDES
		)
	DetailKit.door(sink, front, shell.column(door), 0.95, 2.1, Mat.pick(Mat.AWNINGS, random))
	_window_trims(sink, shell, 1, 2.9, Color("#F4EFE2"), shell.column(door))
	if random.randf() < 0.45:
		sink.prop(
			&"boat_small",
			lot.xf.translated_local(Vector3(lot.width * 0.24, 0.0, -lot.depth + 4.0)).rotated_local(
				Vector3.UP, random.randf() * TAU
			)
		)
	sink.prop(&"crates", lot.xf.translated_local(Vector3(-width * 0.38, 0.0, -room * 0.5)))


## Country house: long, low, veranda all along the front, blue trims.
static func country(lot: Lot, sink: BuildSink) -> void:
	var random := lot.rng()
	var room := random.randf_range(3.0, 5.0)
	var width := lot.width - 2.4
	var depth := random.randf_range(8.5, 11.0)
	var trim: Color = [Color("#2F5F86"), Color("#7D2F35"), Color("#2F6F5B")][lot.look % 3]
	var shell := Shell.create(sink, lot.xf, width, depth, -room - depth * 0.5)
	shell.dress(Mat.STUCCO, Mat.vary(Color("#F4EFE3"), random, 0.03), lot.random_seed, 2.9)
	shell.look(&"blind", &"home_small", &"colonial")
	var cells := shell.cells()
	var door := cells / 2
	for i in cells:
		shell.front_groups.append(
			[1, FacadeStyles.id(&"blind" if i == door else &"colonial"), -1, shell.tint]
		)
	var y := shell.storeys(0.0, 1, 3.2, true)
	shell.solid(0.0, y)
	var tiles := Mat.vary(Mat.pick(Mat.ROOF_TILES, random), random)
	shell.hip_roof(y, 0.55, tiles, Mat.ROOF_TILE, 0.5)
	var front := shell.side(0)
	if sink.is_base:
		var porch := front.translated_local(Vector3(0.0, 2.5, 1.15))
		RoofKit.shed(sink.paint(tiles, Mat.ROOF_TILE), porch, Vector2(width, 2.3), 0.62, 0.2)
	_back_garden(lot, sink, room + depth)
	if not sink.is_near:
		return
	var posts := maxi(int(width / 2.8), 2)
	for i in posts + 1:
		var x := -width * 0.5 + 0.15 + (width - 0.3) * i / posts
		ShapeKit.span(
			sink.paint(trim, Mat.WOOD_FLOOR),
			front,
			Vector3(x - 0.08, 0.0, 2.1),
			Vector3(x + 0.08, 2.55, 2.26),
			ShapeKit.SIDES
		)
	ShapeKit.span(
		sink.paint(Color("#A5583C"), Mat.TILE),
		front,
		Vector3(-width * 0.5, 0.0, 0.0),
		Vector3(width * 0.5, 0.14, 2.35),
		DetailKit.F | DetailKit.LR | DetailKit.T
	)
	DetailKit.door(sink, front, shell.column(door), 1.1, 2.3, trim)
	_window_trims(sink, shell, 1, 3.2, trim, shell.column(door))
	ShapeKit.span(
		sink.paint(trim, Mat.STUCCO),
		front,
		Vector3(-width * 0.5, 0.0, 0.0),
		Vector3(width * 0.5, 0.6, 0.03),
		DetailKit.F | DetailKit.T
	)
	DetailKit.garden_wall(
		sink, lot.xf, Vector3(-width * 0.5, 0.0, -0.2), Vector3(-0.9, 0.0, -0.2), 4, Color.WHITE
	)
	DetailKit.garden_wall(
		sink, lot.xf, Vector3(0.9, 0.0, -0.2), Vector3(width * 0.5, 0.0, -0.2), 4, Color.WHITE
	)


## Highland house: rubble base, timber storey, steep roof, stone chimney.
static func mountain(lot: Lot, sink: BuildSink) -> void:
	var random := lot.rng()
	var room := random.randf_range(3.0, 6.0)
	var width := minf(lot.width - 2.6, random.randf_range(8.5, 12.0))
	var depth := random.randf_range(8.5, 11.0)
	var wood := Mat.vary(
		[Color("#8A5E3C"), Color("#6B4A32"), Color("#A9784C")][lot.look % 3], random
	)
	var shell := Shell.create(sink, lot.xf, width, depth, -room - depth * 0.5)
	shell.dress(Mat.RUBBLE, Color("#D6D0C4"), lot.random_seed, 3.0)
	shell.look(&"blind", &"home_small", &"timber")
	var cells := shell.cells()
	var door := random.randi() % cells
	for i in cells:
		shell.front_groups.append(
			[1, FacadeStyles.id(&"blind" if i == door else &"timber"), -1, shell.tint]
		)
	var y := shell.storeys(0.0, 1, 2.9, true)
	shell.front_groups = []
	shell.dress(Mat.PLANKS, wood, lot.random_seed + 3, 3.0).look(&"timber", &"timber", &"timber")
	y = shell.storeys(y, 1, 2.6)
	shell.solid(0.0, y)
	var slate := Mat.vary(Color("#7A4A38") if lot.look % 2 == 0 else Color("#6A6660"), random)
	var turned := lot.look % 3 == 1
	var ridge := shell.gable_roof(y, 0.95 if not turned else 0.85, slate, Mat.ROOF_TILE, 0.8)
	var chimney := shell.xf.translated_local(Vector3(width * 0.3, 0.0, -depth * 0.18))
	if sink.is_base:
		ShapeKit.box(
			sink.paint(Color("#BDB5A8"), Mat.RUBBLE), chimney, Vector3(0.9, ridge + 0.9, 0.9)
		)
	_back_garden(lot, sink, room + depth)
	if not sink.is_near:
		return
	var front := shell.side(0)
	DetailKit.door(sink, front, shell.column(door), 1.0, 2.1, wood.darkened(0.3))
	DetailKit.balcony(
		sink,
		front,
		Rect2(-width * 0.42, 2.9, width * 0.84, 1.3),
		DetailKit.Rail.BARS,
		wood.darkened(0.15),
		wood.darkened(0.25)
	)
	for x: float in [-width * 0.4, width * 0.4]:
		ShapeKit.beam(
			sink.paint(wood.darkened(0.2), Mat.WOOD_FLOOR),
			front * Vector3(x, 1.9, 0.0),
			front * Vector3(x, 2.75, 1.1),
			0.14,
			0.14
		)
	_window_trims(sink, shell, 1, 2.9, wood.darkened(0.2), shell.column(door))
	sink.prop(
		&"firewood", lot.xf.translated_local(Vector3(-width * 0.5 - 0.6, 0.0, -room - depth * 0.6))
	)
	DetailKit.garden_wall(
		sink, lot.xf, Vector3(-lot.width * 0.5, 0.0, -0.2), Vector3(-1.2, 0.0, -0.2), 3, Color.WHITE
	)
	DetailKit.garden_wall(
		sink, lot.xf, Vector3(1.2, 0.0, -0.2), Vector3(lot.width * 0.5, 0.0, -0.2), 3, Color.WHITE
	)


static func _window_trims(
	sink: BuildSink, shell: Shell, floors: int, floor_h: float, color: Color, door_x: float
) -> void:
	var front := shell.side(0)
	var count := shell.cells()
	var wide := shell.width / count - 1.55
	var batch := sink.paint(color, Mat.STUCCO)
	for level in floors:
		for i in count:
			var x := shell.column(i)
			if level == 0 and absf(x - door_x) < 0.9:
				continue
			DetailKit.trim(
				batch, front, x, level * floor_h + 0.92, (level + 1) * floor_h - 0.5, wide, 0.11
			)


static func _back_garden(lot: Lot, sink: BuildSink, used: float) -> void:
	var room := lot.depth - used
	if room < 4.0 or sink.is_far:
		return
	var random := lot.rng(8)
	var half := lot.width * 0.5 - 1.5
	for i in 1 + int(room > 14.0):
		var at := lot.xf.translated_local(
			Vector3(
				random.randf_range(-half, half), 0.0, -used - room * random.randf_range(0.4, 0.8)
			)
		)
		Gardens.plant(sink, at, Gardens.tree(lot.style, random), random)
	if room > 9.0 and random.randf() < 0.45:
		var shed := lot.xf.translated_local(Vector3(half - 0.6, 0.0, -lot.depth + 2.2))
		if sink.is_base:
			ShapeKit.box(
				sink.paint(Color("#C7A98B"), Mat.BRICK_HOLLOW), shed, Vector3(3.0, 2.3, 2.6)
			)
			ShapeKit.block(
				sink.paint(Color("#B9B3A6"), Mat.CORRUGATED),
				shed,
				Vector3(0.0, 2.36, 0.0),
				Vector3(3.5, 0.1, 3.1),
				ShapeKit.ALL
			)
		sink.block(shed, Vector3(3.0, 2.3, 2.6))


## Swimming pool with a tiled rim, flush with the lawn.
static func _pool(sink: BuildSink, at: Transform3D, size: Vector2) -> void:
	if sink.is_base and not sink.is_far:
		var deck := sink.surface(Color("#E4DCCB"), Mat.G_SLABS)
		ShapeKit.floor_rect(
			deck,
			at,
			-size.x * 0.5 - 2.4,
			size.x * 0.5 + 2.4,
			-size.y * 0.5 - 2.4,
			size.y * 0.5 + 2.4,
			0.03
		)
		var water := sink.paint(Color("#4FC3CF"), Mat.TILE, 6)
		ShapeKit.floor_rect(
			water, at, -size.x * 0.5, size.x * 0.5, -size.y * 0.5, size.y * 0.5, 0.06
		)
	if sink.is_near:
		var rim := sink.paint(Color("#F2EFE6"), Mat.TILE)
		for part: Array in [
			[Vector3(0.0, 0.0, size.y * 0.5 + 0.2), Vector3(size.x + 0.8, 0.14, 0.4)],
			[Vector3(0.0, 0.0, -size.y * 0.5 - 0.2), Vector3(size.x + 0.8, 0.14, 0.4)],
			[Vector3(size.x * 0.5 + 0.2, 0.0, 0.0), Vector3(0.4, 0.14, size.y)],
			[Vector3(-size.x * 0.5 - 0.2, 0.0, 0.0), Vector3(0.4, 0.14, size.y)]
		]:
			ShapeKit.box(rim, at.translated_local(part[0]), part[1])
		for i in 3:
			sink.prop(
				&"lounger",
				at.translated_local(Vector3(size.x * 0.5 + 1.5, 0.03, (i - 1) * 2.0)).rotated_local(
					Vector3.UP, -PI * 0.5
				)
			)
