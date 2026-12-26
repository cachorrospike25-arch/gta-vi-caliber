class_name Midrise
extends RefCounted
## Apartment and office blocks of the inner city, walk-ups, hotels, galleries.


## Five to fourteen storeys of flats in one of six compositions.
static func apartment(lot: Lot, sink: BuildSink) -> void:
	var random := lot.rng()
	var beach := lot.style == &"beachfront"
	var floors := random.randi_range(8, 15) if beach else random.randi_range(5, 12)
	var floor_h := 3.05
	var ground_h := random.randf_range(4.0, 4.8)
	var gap := 0.0 if lot.party_left and lot.party_right else 1.4
	var room: float = random.randf_range(3.0, 5.0) if beach else [0.4, 0.4, 2.8][lot.look % 3]
	var depth := minf(random.randf_range(15.0, 19.0), lot.depth - room - 3.0)
	var width := lot.width - (0.0 if lot.party_left else gap) - (0.0 if lot.party_right else gap)
	var shift := (0.5 if lot.party_right else 0.0) * gap - (0.5 if lot.party_left else 0.0) * gap
	var palette := Mat.COOL_WALLS if lot.look % 2 == 0 else Mat.WARM_WALLS
	var color := Mat.vary(palette[(lot.look + random.randi() % 3) % palette.size()], random)
	var accent := Mat.vary(Mat.VIVID_WALLS[random.randi() % 10], random).lerp(
		Color("#EFE8DA"), 0.25
	)
	var skin: int = [Mat.PASTILHA, Mat.STUCCO, Mat.STUCCO, Mat.STUCCO_WORN][random.randi() % 4]
	var shell := Shell.create(sink, lot.xf, width, depth, -room - depth * 0.5, shift)
	shell.dress(skin, color, lot.random_seed, 3.1)
	var shops := random.randf() < (0.55 if not beach else 0.35)
	shell.look(&"shop" if shops else &"lobby", &"home_small", &"home")
	shell.party(lot.party_right, lot.party_left)
	var y := shell.storeys(0.0, 1, ground_h, true)
	var plan := _balcony_plan(lot.look, shell.cells())
	shell.front_groups = _front_groups(plan, accent)
	y = shell.storeys(y, floors, floor_h)
	shell.solid(0.0, y)
	shell.flat_roof(y, 1.1, Color("#9C958A"), color)
	shell.front_groups = []
	var head := shell.xf.translated_local(Vector3(width * 0.12, y, -depth * 0.12))
	var block := Vector3(minf(width * 0.4, 7.0), random.randf_range(3.4, 5.2), depth * 0.36)
	if sink.is_base:
		RoofDetails.tank_block(sink, head, block, accent if lot.look % 2 == 0 else color, skin)
	sink.block(head, block)
	Gardens.forecourt(lot, sink, room, random)
	if not sink.is_near:
		return
	var front := shell.side(0)
	var half := width * 0.5
	if shops:
		var parts := maxi(roundi(width / 8.0), 1)
		for i in parts:
			Shopfront.add(
				sink,
				front,
				-half + width * i / parts,
				-half + width * (i + 1) / parts,
				ground_h,
				random
			)
	else:
		_portal(sink, front, ground_h, accent, random)
	DetailKit.cornice(
		sink.paint(accent, Mat.STUCCO), front, -half, half, ground_h - 0.12, 0.35, 0.24
	)
	_balconies(lot, sink, shell, plan, ground_h, floors, floor_h, accent)
	for i in shell.cells():
		if plan[i] != 0:
			continue
		for level in floors:
			if random.randf() < 0.22:
				DetailKit.ac_unit(
					sink, front, shell.column(i) + 0.4, ground_h + level * floor_h + 0.22
				)
	RoofDetails.scatter(
		sink, shell.xf.translated_local(Vector3(0.0, y, 0.0)), Vector2(width, depth), random, 0.5
	)


## Ribbon or grid windows, plain and businesslike.
static func office(lot: Lot, sink: BuildSink) -> void:
	var random := lot.rng()
	var floors := random.randi_range(4, 11)
	var floor_h := 3.5
	var ground_h := 4.8
	var depth := minf(random.randf_range(17.0, 23.0), lot.depth - 3.0)
	var style: StringName = [&"ribbon", &"office_grid", &"office_slot"][lot.look % 3]
	var skin: int = [Mat.PANEL, Mat.CONCRETE, Mat.ASHLAR][random.randi() % 3]
	var color := Mat.vary(
		[Color("#D8D2C5"), Color("#BFC4C2"), Color("#C9B79C"), Color("#8E9598")][
			random.randi() % 4
		],
		random
	)
	var shell := Shell.create(sink, lot.xf, lot.width, depth, -depth * 0.5)
	shell.dress(skin, color, lot.random_seed, 3.4 if style != &"office_slot" else 2.0)
	shell.look(&"lobby" if lot.look % 2 == 0 else &"shop", &"office_grid", &"ribbon")
	shell.party(lot.party_right, lot.party_left)
	var y := shell.storeys(0.0, 1, ground_h, true)
	shell.looks[0] = FacadeStyles.id(style)
	y = shell.storeys(y, floors, floor_h)
	shell.solid(0.0, y)
	shell.flat_roof(y, 0.9, Color("#8F8C86"), color)
	Gardens.back(lot, sink, depth)
	if not sink.is_near:
		return
	var front := shell.side(0)
	var half := lot.width * 0.5
	var trim := sink.paint(color.darkened(0.45), Mat.METAL, 90, 90)
	if style == &"ribbon":
		for level in floors + 1:
			var at := ground_h + level * floor_h
			ShapeKit.span(
				trim,
				front,
				Vector3(-half, at - 0.4, 0.0),
				Vector3(half, at - 0.28, 0.42),
				DetailKit.OPEN_SIDES
			)
	else:
		var count := shell.cells()
		for i in count + 1:
			var x := -half + lot.width * i / count
			ShapeKit.span(
				trim,
				front,
				Vector3(x - 0.1, ground_h, 0.0),
				Vector3(x + 0.1, y + 0.4, 0.3),
				DetailKit.F | DetailKit.LR
			)
	var name := SignTable.BUILDINGS[12 + random.randi() % 9]
	_canopy(sink, front, 3.0, ground_h - 1.1, Color("#3A4246"))
	SignKit.write(
		sink,
		front,
		Vector3(0.0, ground_h - 0.45, 0.12),
		SignKit.fit(name, 0.55, lot.width * 0.6),
		name,
		SignKit.Kind.LETTERS,
		Color("#F3EDE0"),
		Color.BLACK
	)
	if lot.look % 2 == 1:
		Shopfront.add(sink, front, -half, -2.0, ground_h - 0.5, random)
		Shopfront.add(sink, front, 2.0, half, ground_h - 0.5, random)
	RoofDetails.scatter(
		sink,
		shell.xf.translated_local(Vector3(0.0, y, 0.0)),
		Vector2(lot.width, depth),
		random,
		0.8
	)


## Three or four plain storeys with a tiled roof and washing lines.
static func walkup(lot: Lot, sink: BuildSink) -> void:
	var random := lot.rng()
	var floors := random.randi_range(2, 3)
	var floor_h := 2.9
	var room := 2.4
	var depth := minf(random.randf_range(10.0, 12.0), lot.depth - room - 3.0)
	var width := lot.width - (0.0 if lot.party_right or lot.party_left else 2.0)
	var color := Mat.vary(Mat.WARM_WALLS[(lot.look + random.randi() % 3) % 8], random)
	var shell := Shell.create(sink, lot.xf, width, depth, -room - depth * 0.5)
	shell.dress(Mat.STUCCO_WORN, color, lot.random_seed, 2.9)
	shell.look(&"home", &"home_small", &"home").party(lot.party_right, lot.party_left)
	var cells := shell.cells()
	shell.front_groups = []
	var stair := cells / 2
	for i in cells:
		shell.front_groups.append(
			[1, FacadeStyles.id(&"cobogo" if i == stair else &"home"), -1, color]
		)
	var y := shell.storeys(0.0, floors + 1, floor_h, true)
	shell.front_groups = []
	shell.solid(0.0, y)
	shell.hip_roof(y, 0.42, Mat.vary(Mat.pick(Mat.ROOF_TILES, random), random))
	Gardens.back(lot, sink, depth + room)
	if not sink.is_near:
		return
	var front := shell.side(0)
	DetailKit.door(sink, front, shell.column(stair), 1.1, 2.2, Mat.pick(Mat.AWNINGS, random))
	_canopy(sink, front, 1.0, 2.75, color.darkened(0.2), shell.column(stair))
	for i in cells:
		if i == stair:
			continue
		for level in floors + 1:
			var x := shell.column(i)
			var base := level * floor_h
			ShapeKit.span(
				sink.paint(color.lightened(0.4), Mat.STUCCO),
				front,
				Vector3(x - 0.85, base + 0.84, 0.0),
				Vector3(x + 0.85, base + 0.94, 0.14),
				DetailKit.OPEN_SIDES
			)
			var roll := random.randf()
			if roll < 0.2:
				DetailKit.ac_unit(sink, front, x, base + 0.18)
			elif roll < 0.4 and level > 0:
				_laundry(sink, front, x, base + 0.75, random)
	DetailKit.garden_wall(
		sink, lot.xf, Vector3(-width * 0.5, 0.0, -0.2), Vector3(-1.2, 0.0, -0.2), 1, color
	)
	DetailKit.garden_wall(
		sink, lot.xf, Vector3(1.2, 0.0, -0.2), Vector3(width * 0.5, 0.0, -0.2), 1, color
	)


## Old arcade building: shops below, large windows and pilasters above.
static func gallery(lot: Lot, sink: BuildSink) -> void:
	var random := lot.rng()
	var floors := random.randi_range(3, 5)
	var floor_h := 3.7
	var ground_h := 4.9
	var depth := minf(random.randf_range(17.0, 21.0), lot.depth - 3.0)
	var color := Mat.vary(Mat.WARM_WALLS[(lot.look * 2 + random.randi() % 2) % 8], random)
	var trim := color.lightened(0.35) if lot.look % 2 == 0 else Color("#D9CDB6")
	var shell := Shell.create(sink, lot.xf, lot.width, depth, -depth * 0.5)
	shell.dress(Mat.ASHLAR if lot.look % 3 == 0 else Mat.STUCCO, color, lot.random_seed, 2.7)
	shell.look(&"shop", &"home", &"home").party(
		lot.party_right or not lot.street_right, lot.party_left or not lot.street_left
	)
	var y := shell.storeys(0.0, 1, ground_h, true)
	shell.looks[0] = FacadeStyles.id(&"home_tall")
	y = shell.storeys(y, floors, floor_h)
	shell.solid(0.0, y)
	shell.flat_roof(y, 1.2, Color("#A29A8D"), color)
	Gardens.back(lot, sink, depth)
	if not sink.is_near:
		return
	var front := shell.side(0)
	var half := lot.width * 0.5
	Shopfront.add(sink, front, -half, half, ground_h - 0.2, random)
	var plaster := sink.paint(trim, Mat.STUCCO)
	DetailKit.cornice(plaster, front, -half, half, ground_h - 0.15, 0.4, 0.35)
	DetailKit.cornice(plaster, front, -half, half, y - 0.4, 0.6, 0.55)
	var count := shell.cells()
	for i in count + 1:
		var x := -half + lot.width * i / count
		ShapeKit.span(
			plaster,
			front,
			Vector3(clampf(x - 0.16, -half, half - 0.3), ground_h + 0.2, 0.0),
			Vector3(clampf(x + 0.16, -half + 0.3, half), y - 0.35, 0.16),
			DetailKit.F | DetailKit.LR
		)
	for level in floors:
		for i in count:
			var x := shell.column(i)
			var base := ground_h + level * floor_h
			if level == 0 or level == floors - 1:
				DetailKit.balcony(
					sink,
					front,
					Rect2(x - 0.85, base, 1.7, 0.6),
					DetailKit.Rail.IRON,
					trim,
					Color("#24282A")
				)
			else:
				DetailKit.trim(plaster, front, x, base + 0.12, base + floor_h - 0.45, 1.15, 0.1)
	RoofDetails.scatter(
		sink,
		shell.xf.translated_local(Vector3(0.0, y, 0.0)),
		Vector2(lot.width, depth),
		random,
		0.3
	)


## Seafront hotel: one balcony per room, bright lobby, name on the roof.
static func hotel(lot: Lot, sink: BuildSink) -> void:
	var random := lot.rng()
	var floors := random.randi_range(10, 21)
	var floor_h := 3.15
	var podium_h := 5.6
	var room := 5.0
	var color := Color("#F2EEE4") if lot.look % 3 != 2 else Mat.vary(Color("#E4D3B8"), random)
	var accent := Mat.pick([Mat.SEA, Mat.RUST_RED, Color("#D8B25E"), Color("#5F8F93")], random)
	var base_w := lot.width - 2.0
	var base_d := lot.depth - room - 4.0
	var podium := Shell.create(sink, lot.xf, base_w, base_d, -room - base_d * 0.5)
	podium.dress(Mat.ASHLAR, Color("#D9CDB8"), lot.random_seed, 4.0)
	podium.look(&"lobby", &"lobby", &"blind")
	podium.storeys(0.0, 1, podium_h, true)
	podium.solid(0.0, podium_h)
	podium.flat_roof(podium_h, 1.0, Color("#C9BFAE"), Color("#D9CDB8"), Mat.TERRAZZO)
	var width := base_w - (6.0 if lot.look % 2 == 0 else 1.5)
	var depth := minf(14.0, base_d - 6.0)
	var tower := Shell.create(sink, lot.xf, width, depth, -room - 2.0 - depth * 0.5)
	tower.dress(Mat.STUCCO, color, lot.random_seed + 9, 4.1)
	tower.look(&"hotel", &"home_small", &"hotel")
	var top := tower.storeys(podium_h, floors, floor_h)
	tower.solid(podium_h, top)
	tower.flat_roof(top, 1.2, Color("#B4ADA0"), color)
	var crown := tower.xf.translated_local(Vector3(0.0, top, -depth * 0.1))
	var crown_size := Vector3(width * 0.45, 5.0, depth * 0.55)
	if sink.is_base:
		RoofDetails.tank_block(sink, crown, crown_size, accent, Mat.PASTILHA)
	sink.block(crown, crown_size)
	Gardens.forecourt(lot, sink, room, random)
	if not sink.is_near:
		return
	var front := tower.side(0)
	var half := width * 0.5
	var cells := tower.cells()
	var glass := lot.look % 2 == 0
	for level in floors:
		var at := podium_h + level * floor_h
		DetailKit.balcony(
			sink,
			front,
			Rect2(-half, at, width, 1.35),
			DetailKit.Rail.GLASS if glass else DetailKit.Rail.BARS,
			color,
			accent if not glass else Mat.METAL_LIGHT
		)
		var wall := sink.paint(color.darkened(0.06), Mat.STUCCO)
		for i in range(1, cells):
			var x := -half + width * i / cells
			ShapeKit.span(
				wall,
				front,
				Vector3(x - 0.07, at, 0.0),
				Vector3(x + 0.07, at + floor_h - 0.16, 1.25),
				DetailKit.F | DetailKit.LR
			)
	var name := SignTable.BUILDINGS[random.randi() % 5]
	var sign_frame := crown.translated_local(Vector3(0.0, 0.0, crown_size.z * 0.5))
	SignKit.write(
		sink,
		sign_frame,
		Vector3(0.0, 3.2, 0.12),
		SignKit.fit(name, 2.4, crown_size.x * 0.96),
		name,
		SignKit.Kind.LETTERS,
		Color("#FFF1D6"),
		Color.BLACK
	)
	var door := podium.side(0)
	_canopy(sink, door, 5.0, 4.1, accent)
	SignKit.write(
		sink,
		door,
		Vector3(0.0, 4.75, 0.15),
		SignKit.fit(name, 0.7, base_w * 0.5),
		name,
		SignKit.Kind.LETTERS,
		Color("#5A4632"),
		Color.BLACK
	)
	DetailKit.cornice(
		sink.paint(accent, Mat.STUCCO), door, -base_w * 0.5, base_w * 0.5, 5.2, 0.5, 0.35
	)


# --- shared parts ------------------------------------------------------------


## Which window columns carry balconies: 0 none, 1 balcony, 2 stair strip.
static func _balcony_plan(look: int, cells: int) -> PackedInt32Array:
	var plan := PackedInt32Array()
	plan.resize(cells)
	for i in cells:
		var mirrored := mini(i, cells - 1 - i)
		match look % 6:
			0:
				plan[i] = 2 if i == cells / 2 else int(mirrored == 0 or mirrored == 1)
			1:
				plan[i] = 1
			2:
				plan[i] = 0
			3:
				plan[i] = int(mirrored == 0)
			4:
				plan[i] = 2 if mirrored == cells / 2 - 1 and cells > 3 else 1 - int(mirrored == 0)
			5:
				plan[i] = int(mirrored % 2 == 1)
	return plan


static func _front_groups(plan: PackedInt32Array, accent: Color) -> Array:
	var groups := []
	for kind in plan:
		var style: StringName = [&"home", &"balcony_door", &"cobogo"][kind]
		var id := FacadeStyles.id(style)
		if not groups.is_empty() and groups[-1][1] == id and kind != 2:
			groups[-1][0] += 1
		else:
			groups.append([1, id, Mat.STUCCO if kind == 2 else -1, accent])
	return groups


static func _balconies(
	lot: Lot,
	sink: BuildSink,
	shell: Shell,
	plan: PackedInt32Array,
	base: float,
	floors: int,
	floor_h: float,
	accent: Color
) -> void:
	var front := shell.side(0)
	var step := shell.width / plan.size()
	var kind: DetailKit.Rail = [
		DetailKit.Rail.GLASS,
		DetailKit.Rail.WALL,
		DetailKit.Rail.BARS,
		DetailKit.Rail.MIXED,
		DetailKit.Rail.BARS,
		DetailKit.Rail.GLASS
	][lot.look % 6]
	var slab := Color("#E9E4D8") if lot.look % 2 == 0 else accent
	var rail := accent if kind != DetailKit.Rail.GLASS else Mat.METAL_LIGHT
	var i := 0
	while i < plan.size():
		if plan[i] != 1:
			i += 1
			continue
		var last := i
		while last + 1 < plan.size() and plan[last + 1] == 1 and last - i < 2:
			last += 1
		var x0 := -shell.width * 0.5 + i * step + 0.12
		var x1 := -shell.width * 0.5 + (last + 1) * step - 0.12
		for level in floors:
			DetailKit.balcony(
				sink, front, Rect2(x0, base + level * floor_h, x1 - x0, 1.45), kind, slab, rail
			)
		i = last + 1


## Entrance of a residential block: framed glass, canopy, name.
static func _portal(
	sink: BuildSink, front: Transform3D, height: float, color: Color, random: RandomNumberGenerator
) -> void:
	_canopy(sink, front, 3.4, 3.1, color)
	for x: float in [-1.75, 1.45]:
		ShapeKit.span(
			sink.paint(color, Mat.PASTILHA),
			front,
			Vector3(x, 0.0, 0.0),
			Vector3(x + 0.3, 3.1, 0.5),
			DetailKit.F | DetailKit.LR
		)
	var name := SignTable.BUILDINGS[5 + random.randi() % 11]
	SignKit.write(
		sink,
		front,
		Vector3(0.0, height - 0.6, 0.06),
		SignKit.fit(name, 0.42, 4.5),
		name,
		SignKit.Kind.LETTERS,
		Color("#3A3F44"),
		Color.BLACK
	)
	sink.lamp(front * Vector3(0.0, 2.8, 1.2), Color(1.0, 0.86, 0.66), 7.0)


static func _canopy(
	sink: BuildSink, front: Transform3D, width: float, y: float, color: Color, x: float = 0.0
) -> void:
	ShapeKit.span(
		sink.paint(color, Mat.PAINT, 110),
		front,
		Vector3(x - width * 0.5, y, 0.0),
		Vector3(x + width * 0.5, y + 0.18, 1.7),
		DetailKit.OPEN_SIDES
	)
	ShapeKit.span(
		sink.paint(Color("#FFE4BC"), Mat.PAINT, 60, 0, 100),
		front,
		Vector3(x - width * 0.3, y - 0.03, 0.5),
		Vector3(x + width * 0.3, y, 0.9),
		DetailKit.OPEN_SIDES
	)


static func _laundry(
	sink: BuildSink, front: Transform3D, x: float, y: float, random: RandomNumberGenerator
) -> void:
	var arm := sink.paint(Mat.METAL_LIGHT, Mat.METAL, 110, 160)
	for side: float in [-0.8, 0.8]:
		ShapeKit.beam(
			arm, front * Vector3(x + side, y, 0.0), front * Vector3(x + side, y, 0.7), 0.02, 0.02
		)
	for i in 4:
		var cloth := sink.paint(Mat.pick(Mat.VIVID_WALLS, random), Mat.FABRIC)
		var left := x - 0.7 + i * 0.36
		var low := y - random.randf_range(0.4, 0.75)
		var z := 0.62
		ShapeKit.panel(cloth, front, left, left + 0.3, low, y, z)
		cloth.rect(
			front * Vector3(left + 0.3, low, z),
			front * Vector3(left, low, z),
			front * Vector3(left, y, z),
			front * Vector3(left + 0.3, y, z)
		)
