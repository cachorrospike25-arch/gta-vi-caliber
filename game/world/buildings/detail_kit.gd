class_name DetailKit
extends RefCounted
## Things fixed to buildings that you notice from the pavement. Frames are
## wall frames: x along the wall, y up from the pavement, z outward.

enum Rail { BARS, GLASS, WALL, IRON, MIXED }

const F := ShapeKit.FRONT
const LR := ShapeKit.LEFT | ShapeKit.RIGHT
const T := ShapeKit.TOP
const B := ShapeKit.BOTTOM
const OPEN_SIDES := F | LR | T | B


static func balcony(
	sink: BuildSink, frame: Transform3D, area: Rect2, kind: Rail, slab: Color, rail: Color
) -> void:
	# area: x, y of the floor, width, depth.
	var x0 := area.position.x
	var x1 := area.end.x
	var y := area.position.y
	var d := area.size.y
	var concrete := sink.paint(slab, Mat.STUCCO)
	ShapeKit.span(concrete, frame, Vector3(x0, y - 0.16, 0.0), Vector3(x1, y, d), OPEN_SIDES)
	railing(sink, frame, x0, x1, y, d, kind, rail)


## Railing around the three open sides of a balcony or terrace edge.
static func railing(
	sink: BuildSink,
	frame: Transform3D,
	x0: float,
	x1: float,
	y: float,
	d: float,
	kind: Rail,
	color: Color
) -> void:
	var z := d - 0.05
	if kind == Rail.WALL or kind == Rail.MIXED:
		var h := 1.0 if kind == Rail.WALL else 0.45
		var wall := sink.paint(color, Mat.STUCCO)
		ShapeKit.span(
			wall,
			frame,
			Vector3(x0, y, z - 0.07),
			Vector3(x1, y + h, z + 0.05),
			F | ShapeKit.BACK | T
		)
		for x: float in [x0, x1 - 0.12]:
			ShapeKit.span(
				wall,
				frame,
				Vector3(x, y, 0.0),
				Vector3(x + 0.12, y + h, z),
				ShapeKit.LEFT | ShapeKit.RIGHT | T
			)
		if kind == Rail.WALL:
			return
	var low := y + (0.45 if kind == Rail.MIXED else 0.0)
	var top := y + 1.05
	if kind == Rail.GLASS:
		var glass := sink.pane(Color(0.62, 0.78, 0.78, 0.2))
		ShapeKit.panel(glass, frame, x0, x1, low + 0.05, top - 0.03, z)
		_side_panel(glass, frame, x0, 0.0, z, low + 0.05, top - 0.03)
		_side_panel(glass, frame, x1, 0.0, z, low + 0.05, top - 0.03)
	else:
		var wire := sink.mesh_wire(color, 4 if kind == Rail.IRON else 0)
		wire.code_b = int((top - low) * 50.0)
		wire.code_c = 12
		wire.code_d = 16
		_wire(wire, frame, Vector3(x0, low, z), Vector3(x1, low, z), top - low)
		_wire(wire, frame, Vector3(x0, low, 0.0), Vector3(x0, low, z), top - low)
		_wire(wire, frame, Vector3(x1, low, 0.0), Vector3(x1, low, z), top - low)
	var hand := sink.paint(color, Mat.METAL, 90, 120)
	ShapeKit.span(
		hand, frame, Vector3(x0, top - 0.03, z - 0.03), Vector3(x1, top + 0.02, z + 0.03), F | T | B
	)


## Upright lattice quad between two points in the frame.
static func wire(
	sink: BuildSink,
	frame: Transform3D,
	from: Vector3,
	to: Vector3,
	height: float,
	kind: int,
	color: Color,
	pitch_cm: int = 12,
	thick_mm: int = 16
) -> void:
	var batch := sink.mesh_wire(color, kind)
	batch.code_b = mini(int(height * 50.0), 255)
	batch.code_c = pitch_cm
	batch.code_d = thick_mm
	_wire(batch, frame, from, to, height)


## Sloping cloth awning with stripes and a valance.
static func awning(
	sink: BuildSink,
	frame: Transform3D,
	x0: float,
	x1: float,
	y: float,
	reach: float,
	color: Color,
	stripe: Color
) -> void:
	var drop := reach * 0.42
	var count := maxi(roundi((x1 - x0) / 0.55), 2)
	var step := (x1 - x0) / count
	for i in count:
		var tone := color if i % 2 == 0 else stripe
		var batch := sink.paint(tone, Mat.FABRIC)
		var a := frame * Vector3(x0 + i * step, y - drop, reach)
		var b := frame * Vector3(x0 + (i + 1) * step, y - drop, reach)
		var c := frame * Vector3(x0 + (i + 1) * step, y, 0.03)
		var d := frame * Vector3(x0 + i * step, y, 0.03)
		batch.rect(a, b, c, d)
		batch.color = tone.darkened(0.25)
		batch.rect(b, a, d, c)
		var flap := Vector3(0.0, -0.24, 0.0)
		batch.color = tone
		batch.rect(a + flap, b + flap, b, a)
		batch.color = tone.darkened(0.3)
		batch.rect(b + flap, a + flap, a, b)
	for x: float in [x0, x1]:
		var batch := sink.paint(color, Mat.FABRIC)
		var top := frame * Vector3(x, y, 0.03)
		var low := frame * Vector3(x, y - drop, 0.03)
		var tip := frame * Vector3(x, y - drop, reach)
		var ta := Vector2.ZERO
		batch.triangle(low, tip, top, ta, Vector2(reach, 0.0), Vector2(0.0, drop))
		batch.triangle(tip, low, top, ta, Vector2(reach, 0.0), Vector2(0.0, drop))
	var arm := sink.paint(Mat.METAL_DARK, Mat.METAL, 110, 120)
	for x: float in [x0 + 0.06, x1 - 0.06]:
		ShapeKit.beam(
			arm,
			frame * Vector3(x, y - drop - 0.55, 0.0),
			frame * Vector3(x, y - drop, reach),
			0.03,
			0.03
		)


## Stepped cornice along a wall, `reach` deep at the top.
static func cornice(
	batch: MeshBatch,
	frame: Transform3D,
	x0: float,
	x1: float,
	y: float,
	reach: float,
	height: float
) -> void:
	for step in 3:
		var out := reach * (0.4 + 0.3 * step)
		var low := y + height * (0.0 if step == 0 else 0.35 + 0.3 * (step - 1))
		var high := y + height * (0.35 + 0.3 * step) + (0.05 * height if step == 2 else 0.0)
		ShapeKit.span(
			batch,
			frame,
			Vector3(x0 - out * 0.5, low, 0.0),
			Vector3(x1 + out * 0.5, high, out),
			F | LR | B | T
		)


## Raised frame around an opening.
static func trim(
	batch: MeshBatch, frame: Transform3D, x: float, y0: float, y1: float, width: float, thick: float
) -> void:
	var half := width * 0.5
	var out := 0.07
	for side: float in [-1.0, 1.0]:
		var from := x + side * half - (thick if side < 0.0 else 0.0)
		ShapeKit.span(batch, frame, Vector3(from, y0, 0.0), Vector3(from + thick, y1, out), F | LR)
	ShapeKit.span(
		batch,
		frame,
		Vector3(x - half - thick * 1.3, y1, 0.0),
		Vector3(x + half + thick * 1.3, y1 + thick * 1.3, out + 0.05),
		OPEN_SIDES
	)
	if y0 > 0.3:
		ShapeKit.span(
			batch,
			frame,
			Vector3(x - half - thick, y0 - 0.1, 0.0),
			Vector3(x + half + thick, y0, out + 0.08),
			OPEN_SIDES
		)


static func ac_unit(sink: BuildSink, frame: Transform3D, x: float, y: float) -> void:
	var case := sink.paint(Color("#DAD9D2"), Mat.PAINT, 120)
	ShapeKit.span(
		case, frame, Vector3(x - 0.42, y, 0.1), Vector3(x + 0.42, y + 0.58, 0.42), OPEN_SIDES
	)
	case.color = Color("#2E3133")
	var fan := (
		frame
		* Transform3D(
			Basis(Vector3.RIGHT, Vector3.BACK, Vector3.DOWN), Vector3(x - 0.1, y + 0.29, 0.43)
		)
	)
	ShapeKit.disc(case, fan, 0.23, 10)
	var arm := sink.paint(Mat.METAL_DARK, Mat.METAL, 120, 90)
	for side: float in [-0.33, 0.33]:
		ShapeKit.span(
			arm,
			frame,
			Vector3(x + side - 0.02, y - 0.05, 0.0),
			Vector3(x + side + 0.02, y, 0.42),
			F | LR | B
		)


## Entrance door with frame, panels, handle, step and a lamp above.
static func door(
	sink: BuildSink, frame: Transform3D, x: float, width: float, height: float, color: Color
) -> void:
	var jamb := sink.paint(color.lightened(0.35), Mat.PAINT, 130)
	trim(jamb, frame, x, 0.0, height, width, 0.1)
	var leaf := sink.paint(color, Mat.WOOD_FLOOR if color.s > 0.2 else Mat.PAINT, 120)
	ShapeKit.panel(leaf, frame, x - width * 0.5, x + width * 0.5, 0.0, height, 0.03)
	var panels := 2 if width < 1.3 else 4
	var step := width / (panels * 0.5)
	for i in panels:
		var left := x - width * 0.5 + (i % maxi(panels / 2, 1)) * step
		var low := 0.18 if i < panels / 2 else height * 0.52
		var high := height * 0.46 if i < panels / 2 else height - 0.16
		ShapeKit.span(
			leaf,
			frame,
			Vector3(left + 0.12, low, 0.03),
			Vector3(left + step - 0.12, high, 0.06),
			F | LR | T | B
		)
	var brass := sink.paint(Color("#C9A24B"), Mat.METAL, 70, 220)
	ShapeKit.span(
		brass,
		frame,
		Vector3(x + width * 0.34, 0.95, 0.05),
		Vector3(x + width * 0.34 + 0.04, 1.15, 0.11),
		OPEN_SIDES
	)
	var stone := sink.paint(Mat.CONCRETE_GRAY, Mat.CONCRETE)
	ShapeKit.span(
		stone,
		frame,
		Vector3(x - width * 0.6, 0.0, 0.0),
		Vector3(x + width * 0.6, 0.06, 0.45),
		F | LR | T
	)
	wall_lamp(sink, frame, x, height + 0.32)


static func wall_lamp(sink: BuildSink, frame: Transform3D, x: float, y: float) -> void:
	var body := sink.paint(Mat.METAL_DARK, Mat.METAL, 100, 160)
	ShapeKit.span(
		body, frame, Vector3(x - 0.05, y, 0.0), Vector3(x + 0.05, y + 0.08, 0.2), OPEN_SIDES
	)
	var bulb := sink.paint(Color("#FFD9A0"), Mat.PAINT, 60, 0, 110)
	ShapeKit.span(
		bulb, frame, Vector3(x - 0.07, y - 0.1, 0.1), Vector3(x + 0.07, y, 0.24), OPEN_SIDES
	)


static func pipe(
	sink: BuildSink, frame: Transform3D, x: float, y0: float, y1: float, color: Color
) -> void:
	var batch := sink.paint(color, Mat.PAINT, 130)
	ShapeKit.cylinder(
		batch, frame.translated_local(Vector3(x, y0, 0.09)), 0.055, 0.055, y1 - y0, 6, false
	)


## Low wall, hedge or fence along the frame's x at depth z.
static func garden_wall(
	sink: BuildSink, frame: Transform3D, from: Vector3, to: Vector3, look: int, color: Color
) -> void:
	var along := to - from
	var length := along.length()
	if length < 0.3:
		return
	var middle := (from + to) * 0.5
	var turn := Transform3D(
		Basis(along / length, Vector3.UP, (along / length).cross(Vector3.UP)), middle
	)
	var at := frame * turn
	match look % 5:
		0:
			var wall := sink.paint(color, Mat.STUCCO)
			ShapeKit.box(wall, at, Vector3(length, 1.7, 0.18))
			var cap := sink.paint(color.darkened(0.25), Mat.CONCRETE)
			ShapeKit.box(
				cap, at.translated_local(Vector3(0.0, 1.7, 0.0)), Vector3(length + 0.06, 0.07, 0.28)
			)
		1:
			var wall := sink.paint(color, Mat.STUCCO)
			ShapeKit.box(wall, at, Vector3(length, 0.7, 0.2))
			wire(
				sink,
				at,
				Vector3(-length * 0.5, 0.7, 0.0),
				Vector3(length * 0.5, 0.7, 0.0),
				1.15,
				0,
				Color("#2F3436"),
				13,
				18
			)
		2:
			var hedge := sink.paint(Color.WHITE, Mat.HEDGE)
			ShapeKit.box(hedge, at, Vector3(length, 1.25, 0.55))
		3:
			var wall := sink.paint(Color.WHITE, Mat.RUBBLE)
			ShapeKit.box(wall, at, Vector3(length, 0.95, 0.3))
			var cap := sink.paint(Color("#CFC8BA"), Mat.CONCRETE)
			ShapeKit.box(
				cap,
				at.translated_local(Vector3(0.0, 0.95, 0.0)),
				Vector3(length + 0.06, 0.08, 0.38)
			)
		4:
			var posts := sink.paint(Color("#EDE8DC"), Mat.PLANKS)
			ShapeKit.box(posts, at, Vector3(length, 1.0, 0.05), ShapeKit.NO_BOTTOM)
	sink.block(at, Vector3(length, 1.7, 0.25))


static func _side_panel(
	batch: MeshBatch, frame: Transform3D, x: float, z0: float, z1: float, y0: float, y1: float
) -> void:
	batch.rect(
		frame * Vector3(x, y0, z0),
		frame * Vector3(x, y0, z1),
		frame * Vector3(x, y1, z1),
		frame * Vector3(x, y1, z0)
	)


static func _wire(
	batch: MeshBatch, frame: Transform3D, from: Vector3, to: Vector3, height: float
) -> void:
	var up := Vector3(0.0, height, 0.0)
	batch.rect(frame * from, frame * to, frame * (to + up), frame * (from + up))
