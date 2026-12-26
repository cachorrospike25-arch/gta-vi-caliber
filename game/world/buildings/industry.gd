class_name Industry
extends RefCounted
## Warehouses, factories, tank farms and container depots.


static func warehouse(lot: Lot, sink: BuildSink) -> void:
	var random := lot.rng()
	var room := random.randf_range(8.0, 12.0)
	var width := lot.width - random.randf_range(4.0, 8.0)
	var depth := lot.depth - room - 3.0
	var height := random.randf_range(6.5, 9.0)
	var brick := lot.look % 3 != 1
	var color := (
		Mat.vary(Color("#E3B9A0"), random)
		if brick
		else Mat.vary(Mat.COOL_WALLS[random.randi() % 7], random)
	)
	var shell := Shell.create(sink, lot.xf, width, depth, -room - depth * 0.5)
	shell.dress(Mat.BRICK if brick else Mat.CORRUGATED, color, lot.random_seed, 5.4)
	shell.look(&"roller", &"vent", &"vent")
	var y := shell.storeys(0.0, 1, height, true)
	shell.solid(0.0, y)
	var tin := Mat.vary(Color("#A9A79F") if lot.look % 2 == 0 else Color("#9A6A54"), random)
	var spans := 1 + int(width > 34.0)
	for i in spans:
		var part := Shell.create(
			sink, shell.xf, width / spans, depth, 0.0, width / spans * (i - (spans - 1) * 0.5)
		)
		part.dress(shell.skin, color, 0, 5.4)
		part.gable_roof(y, 0.3, tin, Mat.CORRUGATED, 0.4)
	_yard(lot, sink, room, random)
	if not sink.is_near:
		return
	var front := shell.side(0)
	var half := width * 0.5
	var steel := sink.paint(Color("#5E6466"), Mat.CORRUGATED, 120, 90)
	ShapeKit.span(
		steel,
		front,
		Vector3(-half + 0.6, height * 0.68, 0.0),
		Vector3(half - 0.6, height * 0.68 + 0.12, 2.6),
		DetailKit.OPEN_SIDES
	)
	var pier := sink.paint(color.darkened(0.12), shell.skin)
	for i in shell.cells() + 1:
		var x := -half + width * i / shell.cells()
		ShapeKit.span(
			pier,
			front,
			Vector3(clampf(x - 0.25, -half, half - 0.5), 0.0, 0.0),
			Vector3(clampf(x + 0.25, -half + 0.5, half), y + 0.2, 0.22),
			DetailKit.F | DetailKit.LR
		)
	var number := 1 + (lot.random_seed & 0xFFFF) % 6
	var text := (
		"Armazém %d" % number
		if lot.style == &"port"
		else SignTable.BUILDINGS[28 + random.randi() % 9]
	)
	SignKit.board(
		sink,
		front,
		Vector3(0.0, y + 0.2, 0.3),
		SignKit.fit(text, 1.5, width * 0.6),
		text,
		SignKit.Kind.PAINTED,
		Color("#F3EDE0"),
		Mat.STEEL if lot.look % 2 == 0 else Mat.RUST_RED
	)
	for i in 3:
		DetailKit.wall_lamp(sink, front, half * (i - 1) * 0.7, height * 0.66)
	for i in 3:
		RoofDetails.vent(
			sink, shell.xf.translated_local(Vector3(half * (i - 1) * 0.5, y + 1.0, -depth * 0.2))
		)


## Sawtooth halls with a chimney, silo or tank beside them.
static func factory(lot: Lot, sink: BuildSink) -> void:
	var random := lot.rng()
	var room := random.randf_range(7.0, 10.0)
	var width := lot.width * 0.72
	var depth := lot.depth - room - 3.0
	var height := random.randf_range(7.0, 9.5)
	var mirror := 1.0 if lot.look % 2 == 0 else -1.0
	var shift := mirror * lot.width * 0.12
	var color := Mat.vary(Color("#DDB49C"), random)
	var shell := Shell.create(sink, lot.xf, width, depth, -room - depth * 0.5, shift)
	shell.dress(Mat.BRICK, color, lot.random_seed, 4.4).look(&"sash", &"sash", &"vent")
	var y := shell.storeys(0.0, 1, height, true)
	shell.solid(0.0, y)
	var teeth := maxi(int(width / 8.0), 2)
	if sink.is_base:
		_sawtooth(sink, shell, y, teeth, color)
	var stack := lot.xf.translated_local(
		Vector3(-mirror * lot.width * 0.36, 0.0, -room - depth * 0.6)
	)
	if lot.look % 3 != 2:
		_chimney(sink, stack, random.randf_range(26.0, 40.0), random)
	else:
		_silo(sink, stack, 3.4, 14.0)
	_silo(sink, stack.translated_local(Vector3(0.0, 0.0, 10.0)), 2.6, 8.0)
	_yard(lot, sink, room, random)
	if not sink.is_near:
		return
	var front := shell.side(0)
	var half := width * 0.5
	var pier := sink.paint(color.darkened(0.1), Mat.BRICK)
	for i in shell.cells() + 1:
		var x := -half + width * i / shell.cells()
		ShapeKit.span(
			pier,
			front,
			Vector3(clampf(x - 0.3, -half, half - 0.6), 0.0, 0.0),
			Vector3(clampf(x + 0.3, -half + 0.6, half), y, 0.28),
			DetailKit.F | DetailKit.LR
		)
	var name := SignTable.BUILDINGS[31 + random.randi() % 6]
	SignKit.board(
		sink,
		front,
		Vector3(0.0, y - 0.6, 0.45),
		SignKit.fit(name, 1.4, width * 0.6),
		name,
		SignKit.Kind.PAINTED,
		Color("#F3EDE0"),
		Mat.STEEL
	)
	DetailKit.door(sink, front, shell.column(0), 1.6, 2.6, Color("#3F5F6F"))
	var pipe := sink.paint(Color("#8D938F"), Mat.METAL, 110, 150)
	var side := shell.side(1 if mirror < 0.0 else 3)
	for i in 3:
		var z := -depth * 0.3 + i * 1.1
		ShapeKit.beam(
			pipe,
			side * Vector3(z, 4.0 + i * 0.5, 0.0),
			side * Vector3(z, 4.0 + i * 0.5, 5.0),
			0.28,
			0.28
		)


static func tank_farm(lot: Lot, sink: BuildSink) -> void:
	var random := lot.rng()
	var count := maxi(int(lot.width / 15.0), 2)
	for i in count:
		for row in 2:
			var radius := random.randf_range(4.2, 5.6)
			var at := lot.xf.translated_local(
				Vector3(lot.width * ((i + 0.5) / count - 0.5), 0.0, -13.0 - row * 17.0)
			)
			_silo(sink, at, radius, random.randf_range(7.0, 11.0))
	_yard(lot, sink, 6.0, random)


## Open yard with stacked containers, a site office and a fence.
static func depot(lot: Lot, sink: BuildSink) -> void:
	var random := lot.rng()
	var office := Shell.create(sink, lot.xf, 9.0, 6.0, -9.0, -lot.width * 0.5 + 7.0)
	office.dress(Mat.PANEL, Color("#D9D5CA"), lot.random_seed, 2.8).look(&"home_wide", &"home_wide")
	var y := office.storeys(0.0, 2, 2.9, true)
	office.solid(0.0, y)
	office.flat_roof(y, 0.4, Color("#96938C"), Color("#D9D5CA"))
	var rows := maxi(int((lot.depth - 18.0) / 7.0), 1)
	var columns := maxi(int((lot.width - 4.0) / 14.0), 1)
	for row in rows:
		for column in columns:
			var at := lot.xf.translated_local(
				Vector3(-lot.width * 0.5 + 9.0 + column * 14.0, 0.0, -17.0 - row * 7.0)
			)
			container_stack(sink, at, random.randi_range(1, 3), random)
	_yard(lot, sink, 6.0, random)


## Stack of 12 m shipping containers lying along the frame's x.
static func container_stack(
	sink: BuildSink, at: Transform3D, levels: int, random: RandomNumberGenerator
) -> void:
	for level in levels:
		var color := Mat.vary(
			Mat.pick(
				[
					Color("#B5532A"),
					Color("#2F6F73"),
					Color("#34506E"),
					Color("#C79A3A"),
					Color("#7D2F35"),
					Color("#8D938F"),
					Color("#3B5B49")
				],
				random
			),
			random
		)
		var spot := at.translated_local(
			Vector3(random.randf_range(-0.12, 0.12), level * 2.6, random.randf_range(-0.06, 0.06))
		)
		if sink.is_base:
			ShapeKit.box(sink.paint(color, Mat.CONTAINER, 0, 40), spot, Vector3(12.2, 2.58, 2.44))
	sink.block(at, Vector3(12.2, levels * 2.6, 2.44))


static func _sawtooth(sink: BuildSink, shell: Shell, y: float, teeth: int, color: Color) -> void:
	var step := shell.width / teeth
	var rise := 2.6
	var half_d := shell.depth * 0.5
	var glazing := FacadeStyles.id(&"sash")
	for i in teeth:
		var x0 := -shell.width * 0.5 + i * step
		var x1 := x0 + step
		var at := shell.xf
		var roof := sink.paint(Color("#A5A29A"), Mat.CORRUGATED)
		roof.rect(
			at * Vector3(x0, y, half_d + 0.2),
			at * Vector3(x1, y + rise, half_d + 0.2),
			at * Vector3(x1, y + rise, -half_d - 0.2),
			at * Vector3(x0, y, -half_d - 0.2)
		)
		var gable := sink.paint(color, Mat.BRICK)
		for z: float in [half_d, -half_d]:
			var a := at * Vector3(x0, y, z)
			var b := at * Vector3(x1, y, z)
			var c := at * Vector3(x1, y + rise, z)
			if z < 0.0:
				gable.triangle(b, a, c, Vector2(step, 0.0), Vector2.ZERO, Vector2(step, rise))
			else:
				gable.triangle(a, b, c, Vector2.ZERO, Vector2(step, 0.0), Vector2(step, rise))
		var glass := sink.facade
		glass.pen(Color("#7A8085"), Mat.METAL, glazing, i * 31, 0)
		var bays := maxi(int(shell.depth / 4.0), 1)
		glass.uv2 = Vector2(shell.depth / bays, rise + 1.6)
		glass.quad(
			at * Vector3(x1, y, half_d),
			at * Vector3(x1, y, -half_d),
			at * Vector3(x1, y + rise, -half_d),
			at * Vector3(x1, y + rise, half_d),
			Vector2(0.0, 0.3),
			Vector2(bays, 0.3),
			Vector2(bays, 0.95),
			Vector2(0.0, 0.95)
		)


static func _chimney(
	sink: BuildSink, at: Transform3D, height: float, random: RandomNumberGenerator
) -> void:
	if sink.is_base:
		var sides := 8 if sink.is_far else 14
		ShapeKit.box(sink.paint(Color("#C99A80"), Mat.BRICK), at, Vector3(4.4, 3.2, 4.4))
		var foot := at.translated_local(Vector3(0.0, 3.2, 0.0))
		ShapeKit.cylinder(
			sink.paint(Color("#D8A98E"), Mat.BRICK), foot, 1.7, 1.05, height - 3.2, sides, false
		)
		var top := at.translated_local(Vector3(0.0, height - 2.2, 0.0))
		ShapeKit.cylinder(
			sink.paint(Color("#E9E2D4"), Mat.PAINT), top, 1.16, 1.12, 0.8, sides, false
		)
		ShapeKit.cylinder(
			sink.paint(Color("#3A3431"), Mat.CONCRETE),
			top.translated_local(Vector3(0.0, 1.9, 0.0)),
			1.25,
			1.25,
			0.35,
			sides
		)
		if not sink.is_far and random.randf() < 0.6:
			sink.extras.append([&"smoke", at.translated_local(Vector3(0.0, height, 0.0))])
	sink.block(at, Vector3(3.6, height, 3.6))


static func _silo(sink: BuildSink, at: Transform3D, radius: float, height: float) -> void:
	if sink.is_base:
		var sides := 10 if sink.is_far else 20
		var body := sink.paint(Color("#D3D2CB"), Mat.METAL, 120, 60)
		ShapeKit.cylinder(body, at, radius, radius, height, sides, false)
		ShapeKit.cylinder(
			body,
			at.translated_local(Vector3(0.0, height, 0.0)),
			radius,
			radius * 0.2,
			radius * 0.25,
			sides
		)
		var band := sink.paint(Mat.RUST_RED, Mat.PAINT, 120)
		ShapeKit.cylinder(
			band,
			at.translated_local(Vector3(0.0, height * 0.78, 0.0)),
			radius + 0.03,
			radius + 0.03,
			0.7,
			sides,
			false
		)
	sink.block(at, Vector3(radius * 1.72, height, radius * 1.72))
	if not sink.is_near:
		return
	var ladder := Transform3D(at.basis, at * Vector3(0.0, 0.0, radius + 0.12))
	DetailKit.wire(
		sink,
		ladder,
		Vector3(-0.25, 0.3, 0.0),
		Vector3(0.25, 0.3, 0.0),
		minf(height - 0.3, 5.0),
		2,
		Color("#C79A3A"),
		30,
		30
	)


## Fence with a gate along the street, pallets and barrels on the forecourt.
static func _yard(lot: Lot, sink: BuildSink, room: float, random: RandomNumberGenerator) -> void:
	if not sink.is_near:
		return
	var half := lot.width * 0.5
	var gate := random.randf_range(-0.2, 0.2) * lot.width
	for part: Array in [[-half + 0.1, gate - 4.5], [gate + 4.5, half - 0.1]]:
		if part[1] - part[0] < 1.0:
			continue
		var from := Vector3(part[0], 0.0, -0.3)
		var to := Vector3(part[1], 0.0, -0.3)
		DetailKit.wire(sink, lot.xf, from, to, 2.4, 1, Color("#8F9694"))
		sink.block_span(lot.xf, Vector3(part[0], 0.0, -0.36), Vector3(part[1], 2.4, -0.24))
	for x: float in [gate - 4.5, gate + 4.5]:
		var post := lot.xf.translated_local(Vector3(x, 0.0, -0.3))
		ShapeKit.box(sink.paint(Color("#C9A24B"), Mat.PAINT, 120), post, Vector3(0.35, 2.7, 0.35))
		sink.block(post, Vector3(0.35, 2.7, 0.35))
	for i in 4:
		var at := lot.xf.translated_local(
			Vector3(
				random.randf_range(-half + 2.0, half - 2.0),
				0.0,
				-random.randf_range(2.0, room - 1.5)
			)
		)
		if absf((lot.xf.affine_inverse() * at.origin).x - gate) < 5.5:
			continue
		sink.prop(
			[&"pallet", &"barrels", &"crates", &"tyres"][random.randi() % 4],
			at.rotated_local(Vector3.UP, random.randf() * TAU)
		)
