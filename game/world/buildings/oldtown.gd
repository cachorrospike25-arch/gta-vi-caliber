class_name OldTown
extends RefCounted
## Low streets with joined walls: commercial townhouses with shops, the
## painted row houses of the workers' district, small workshops.


## Two or three storeys, shop below, tall shuttered windows and iron
## balconies above, ornate parapet or tiled eaves.
static func sobrado(lot: Lot, sink: BuildSink) -> void:
	var random := lot.rng()
	var floors := 1 + int(random.randf() < 0.75) + int(random.randf() < 0.3)
	var ground_h := random.randf_range(3.9, 4.5)
	var floor_h := random.randf_range(3.3, 3.8)
	var depth := minf(random.randf_range(14.0, 19.0), lot.depth - 3.0)
	var color := Mat.vary(Mat.VIVID_WALLS[(lot.look * 3 + random.randi() % 3) % 10], random)
	var skin: int = [Mat.STUCCO, Mat.STUCCO_WORN, Mat.STUCCO, Mat.AZULEJO][random.randi() % 4]
	if skin == Mat.AZULEJO:
		color = Color("#F2F2EC")
	var shell := Shell.create(sink, lot.xf, lot.width, depth, -depth * 0.5)
	shell.dress(skin, color, lot.random_seed, random.randf_range(2.2, 2.8))
	shell.look(&"shop", &"home_small", &"home").party(lot.party_right, lot.party_left)
	if lot.street_right or lot.street_left:
		shell.look(&"shop", &"colonial", &"home").party(
			lot.party_right or not lot.street_right, lot.party_left or not lot.street_left
		)
	var y := shell.storeys(0.0, 1, ground_h, true)
	var upper: StringName = &"colonial_door" if lot.look % 2 == 0 else &"colonial"
	shell.looks[0] = FacadeStyles.id(upper)
	y = shell.storeys(y, floors, floor_h)
	shell.solid(0.0, y)
	var tiled := lot.look % 3 == 1
	var trim := Color("#F4EEDF") if color.get_luminance() < 0.75 else color.darkened(0.35)
	if tiled:
		shell.gable_roof(y, 0.5, Mat.vary(Mat.pick(Mat.ROOF_TILES, random), random))
	else:
		shell.flat_roof(y, 1.1, Color("#A39C90"), color)
	Gardens.back(lot, sink, depth)
	if not sink.is_near:
		return
	var front := shell.side(0)
	var half := lot.width * 0.5
	Shopfront.add(sink, front, -half, half, ground_h, random)
	var plaster := sink.paint(trim, Mat.STUCCO)
	DetailKit.cornice(plaster, front, -half, half, ground_h - 0.05, 0.22, 0.24)
	for x: float in [-half, half - 0.4]:
		ShapeKit.span(
			plaster,
			front,
			Vector3(x, ground_h, 0.0),
			Vector3(x + 0.4, y, 0.1),
			DetailKit.F | DetailKit.LR
		)
	if not tiled:
		DetailKit.cornice(plaster, front, -half, half, y - 0.3, 0.42, 0.4)
		_pediment(plaster, front, half, y + 1.1, lot.look)
	else:
		for i in int(lot.width / 0.6):
			var x := -half + 0.3 + i * 0.6
			ShapeKit.span(
				plaster,
				front,
				Vector3(x - 0.06, y - 0.2, 0.0),
				Vector3(x + 0.06, y - 0.05, 0.42),
				DetailKit.OPEN_SIDES
			)
	for level in floors:
		_upper_windows(sink, shell, ground_h + level * floor_h, floor_h, upper, trim)
	DetailKit.pipe(sink, front, half - 0.55, 0.0, y - 0.3, trim.darkened(0.2))
	if random.randf() < 0.6:
		DetailKit.ac_unit(sink, front, shell.column(0) + 0.9, ground_h + 0.25)
	RoofDetails.plastic_tank(
		sink,
		shell.xf.translated_local(
			Vector3(half * 0.3, y + (depth * 0.1 if tiled else 0.0), -depth * 0.2)
		)
	)


## One or two storeys on the pavement line, bright paint, stepped front wall.
static func rowhouse(lot: Lot, sink: BuildSink) -> void:
	var random := lot.rng()
	var floors := 1 + int(random.randf() < 0.45)
	var floor_h := random.randf_range(3.1, 3.4)
	var depth := minf(random.randf_range(11.0, 15.0), lot.depth - 4.0)
	var palette := Mat.VIVID_WALLS if lot.style == &"workers" else Mat.WARM_WALLS
	var color := Mat.vary(palette[(lot.look * 2 + random.randi() % 2) % palette.size()], random)
	var skin := Mat.STUCCO_WORN if random.randf() < 0.5 else Mat.STUCCO
	var shell := Shell.create(sink, lot.xf, lot.width, depth, -depth * 0.5)
	shell.dress(skin, color, lot.random_seed, random.randf_range(2.5, 3.2))
	shell.look(&"home", &"home_small", &"home").party(
		lot.party_right or not lot.street_right, lot.party_left or not lot.street_left
	)
	var cells := shell.cells()
	var door := random.randi() % cells
	shell.front_groups = []
	for i in cells:
		var kind := &"blind" if i == door else (&"colonial" if lot.look % 2 == 0 else &"home")
		shell.front_groups.append([1, FacadeStyles.id(kind), -1, color])
	var y := shell.storeys(0.0, 1, floor_h, true)
	shell.front_groups = []
	if floors > 1:
		shell.looks[0] = FacadeStyles.id(&"home_tall" if lot.look % 3 == 0 else &"home")
		y = shell.storeys(y, 1, floor_h)
	shell.solid(0.0, y)
	var trim := Color("#F6F1E4") if lot.look % 2 == 0 else color.darkened(0.4)
	var parapet := lot.look % 4 != 3
	if parapet:
		shell.flat_roof(y, 0.9, Color("#A79F91"), color)
	else:
		shell.gable_roof(y, 0.45, Mat.vary(Mat.pick(Mat.ROOF_TILES, random), random))
	Gardens.back(lot, sink, depth)
	if not sink.is_near:
		return
	var front := shell.side(0)
	var half := lot.width * 0.5
	var plinth := sink.paint(trim.darkened(0.15), Mat.STUCCO)
	ShapeKit.span(
		plinth,
		front,
		Vector3(-half, 0.0, 0.0),
		Vector3(half, 0.55, 0.05),
		DetailKit.F | DetailKit.T
	)
	var plaster := sink.paint(trim, Mat.STUCCO)
	if parapet:
		DetailKit.cornice(plaster, front, -half, half, y - 0.15, 0.2, 0.22)
		_pediment(plaster, front, half, y + 0.9, lot.look + 1)
	for level in floors:
		for i in cells:
			var x := shell.column(i)
			var base := level * floor_h
			if level == 0 and i == door:
				DetailKit.door(sink, front, x, 0.95, 2.2, Mat.pick(Mat.AWNINGS, random))
				continue
			var wide := lot.width / cells - 1.5
			DetailKit.trim(
				sink.paint(trim, Mat.STUCCO),
				front,
				x,
				base + 0.95,
				base + floor_h - 0.5,
				wide,
				0.12
			)
			if level == 0:
				DetailKit.wire(
					sink,
					front,
					Vector3(x - wide * 0.5, 0.97, 0.05),
					Vector3(x + wide * 0.5, 0.97, 0.05),
					floor_h - 1.5,
					4,
					Color("#2E3234"),
					13,
					14
				)
	DetailKit.pipe(sink, front, half - 0.2, 0.0, y - 0.2, color.lightened(0.2))
	RoofDetails.plastic_tank(
		sink,
		shell.xf.translated_local(
			Vector3(-half * 0.35, y + (0.9 if not parapet else 0.0), -depth * 0.12)
		)
	)
	if parapet and random.randf() < 0.7:
		RoofDetails.dish(sink, shell.xf.translated_local(Vector3(half * 0.4, y, 0.0)), 0.4)


## Ground-floor garage or repair shop with roller doors and a tin roof.
static func workshop(lot: Lot, sink: BuildSink) -> void:
	var random := lot.rng()
	var height := random.randf_range(4.8, 5.8)
	var depth := minf(random.randf_range(15.0, 20.0), lot.depth - 3.0)
	var color := Mat.vary(Mat.COOL_WALLS[(lot.look + random.randi() % 2) % 7], random)
	var shell := Shell.create(sink, lot.xf, lot.width, depth, -depth * 0.5)
	shell.dress(Mat.BRICK if lot.look % 3 == 0 else Mat.STUCCO_WORN, color, lot.random_seed, 3.8)
	if shell.skin == Mat.BRICK:
		shell.tint = Color("#E8D2C2")
	shell.look(&"roller", &"vent", &"home_small").party(
		lot.party_right or not lot.street_right, lot.party_left or not lot.street_left
	)
	shell.storeys(0.0, 1, height, true)
	shell.solid(0.0, height)
	shell.gable_roof(height, 0.22, Color("#B7B2A6"), Mat.CORRUGATED, 0.35)
	Gardens.back(lot, sink, depth)
	if not sink.is_near:
		return
	var front := shell.side(0)
	var half := lot.width * 0.5
	var names: PackedStringArray = [
		"Oficina Dois Pistões",
		"Borracharia do Zé",
		"Auto Peças Biela",
		"Serralheria União",
		"Ferragens Bigorna"
	]
	var text := names[random.randi() % names.size()]
	var high := SignKit.fit(text, 0.8, lot.width * 0.8)
	SignKit.board(
		sink,
		front,
		Vector3(0.0, height - 0.35, 0.2),
		high,
		text,
		SignKit.Kind.PAINTED,
		SignKit.INKS[random.randi() % 3],
		SignKit.BOARDS[random.randi() % 8]
	)
	for x: float in [-half, half - 0.35]:
		ShapeKit.span(
			sink.paint(Mat.CONCRETE_GRAY, Mat.CONCRETE),
			front,
			Vector3(x, 0.0, 0.0),
			Vector3(x + 0.35, height, 0.12),
			DetailKit.F | DetailKit.LR
		)
	DetailKit.wall_lamp(sink, front, 0.0, height - 1.1)
	RoofDetails.vent(sink, shell.xf.translated_local(Vector3(half * 0.4, height + 0.6, 0.0)))
	sink.prop(&"tyres", lot.xf.translated_local(Vector3(half - 0.8, 0.0, 0.7)))


## Shutter frames, balconies with iron rails.
static func _upper_windows(
	sink: BuildSink, shell: Shell, base: float, height: float, style: StringName, trim: Color
) -> void:
	var front := shell.side(0)
	var count := shell.cells()
	var wide := shell.width / count - 1.5
	var tall := style == &"colonial_door"
	for i in count:
		var x := shell.column(i)
		var low := base + (0.05 if tall else 0.75)
		DetailKit.trim(sink.paint(trim, Mat.STUCCO), front, x, low, base + height - 0.6, wide, 0.13)
		if tall:
			DetailKit.balcony(
				sink,
				front,
				Rect2(x - wide * 0.5 - 0.25, base, wide + 0.5, 0.55),
				DetailKit.Rail.IRON,
				trim,
				Color("#26292B")
			)


## Raised middle of a front wall, in a few period shapes.
static func _pediment(
	batch: MeshBatch, front: Transform3D, half: float, y: float, look: int
) -> void:
	var z := -0.22
	match look % 4:
		0:
			for step in 3:
				var w := half * (0.62 - 0.17 * step)
				ShapeKit.span(
					batch,
					front,
					Vector3(-w, y + step * 0.28, z),
					Vector3(w, y + (step + 1) * 0.28, 0.04),
					ShapeKit.ALL & ~ShapeKit.BOTTOM
				)
		1:
			for i in 7:
				var x0 := lerpf(-half * 0.5, half * 0.5, i / 7.0)
				var x1 := lerpf(-half * 0.5, half * 0.5, (i + 1) / 7.0)
				var rise := cos((i - 3) / 3.6 * PI * 0.5) * 0.9
				ShapeKit.span(
					batch,
					front,
					Vector3(x0, y, z),
					Vector3(x1, y + rise, 0.02),
					ShapeKit.ALL & ~ShapeKit.BOTTOM
				)
		2:
			for x: float in [-half + 0.2, 0.0, half - 0.2]:
				ShapeKit.span(
					batch,
					front,
					Vector3(x - 0.2, y, z),
					Vector3(x + 0.2, y + 0.45, 0.06),
					ShapeKit.ALL & ~ShapeKit.BOTTOM
				)
				ShapeKit.lathe(
					batch,
					front.translated_local(Vector3(x, y + 0.45, -0.08)),
					PackedVector2Array(
						[
							Vector2(0.06, 0.0),
							Vector2(0.16, 0.16),
							Vector2(0.13, 0.32),
							Vector2(0.02, 0.5)
						]
					),
					8
				)
		3:
			ShapeKit.span(
				batch, front, Vector3(-half, y, z), Vector3(half, y + 0.1, 0.12), ShapeKit.ALL
			)
