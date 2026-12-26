class_name SignKit
extends RefCounted
## Boards and loose letters with text from the sign atlas.

enum Kind { PAINTED, BACKLIT, NEON, LETTERS }

const INKS: Array[Color] = [
	Color("#F3EDE0"),
	Color("#FFFFFF"),
	Color("#F4D35E"),
	Color("#2B3A46"),
	Color("#F7E7C6"),
]
const BOARDS: Array[Color] = [
	Color("#7D2F35"),
	Color("#2F6F73"),
	Color("#34506E"),
	Color("#3B5B49"),
	Color("#B5532A"),
	Color("#2B2F33"),
	Color("#C79A3A"),
	Color("#5B3F5F"),
]


## Width a text takes at a given height.
static func width_of(text: String, height: float) -> float:
	var cell: Array = SignTable.CELLS.get(text, [0, 0, 100])
	return height * float(cell[2]) / SignTable.ROW


## Largest height (up to `height`) at which the text fits in `room`.
static func fit(text: String, height: float, room: float) -> float:
	return minf(height, height * room / maxf(width_of(text, height), 0.01))


## Text centred at (x, y) on a wall frame, facing +z at depth z.
static func write(
	sink: BuildSink,
	frame: Transform3D,
	at: Vector3,
	height: float,
	text: String,
	kind: Kind,
	ink: Color,
	board: Color = Color.BLACK
) -> void:
	var cell: Array = SignTable.CELLS.get(text, [])
	if cell.is_empty():
		return
	var half := height * float(cell[2]) / SignTable.ROW * 0.5
	var u0: float = (cell[0] + 0.5) / SignTable.SIZE
	var u1: float = (cell[0] + cell[2] - 0.5) / SignTable.SIZE
	var v0: float = (cell[1] + 0.5) / SignTable.SIZE
	var v1: float = (cell[1] + SignTable.ROW - 0.5) / SignTable.SIZE
	var batch := sink.signs
	batch.pen(ink, int(board.r * 255.0), int(board.g * 255.0), int(board.b * 255.0), kind)
	batch.quad_n(
		frame * Vector3(at.x - half, at.y - height * 0.5, at.z),
		frame * Vector3(at.x + half, at.y - height * 0.5, at.z),
		frame * Vector3(at.x + half, at.y + height * 0.5, at.z),
		frame * Vector3(at.x - half, at.y + height * 0.5, at.z),
		frame.basis.z,
		Vector2(u0, v1),
		Vector2(u1, v1),
		Vector2(u1, v0),
		Vector2(u0, v0)
	)


## Board with a body, centred at x, standing out from the wall.
static func board(
	sink: BuildSink,
	frame: Transform3D,
	at: Vector3,
	height: float,
	text: String,
	kind: Kind,
	ink: Color,
	color: Color
) -> void:
	var half := width_of(text, height) * 0.5
	var case := sink.paint(color.darkened(0.3), Mat.PAINT, 110)
	ShapeKit.span(
		case,
		frame,
		Vector3(at.x - half - 0.05, at.y - height * 0.5 - 0.05, at.z - 0.14),
		Vector3(at.x + half + 0.05, at.y + height * 0.5 + 0.05, at.z - 0.01),
		ShapeKit.ALL & ~ShapeKit.BACK
	)
	write(sink, frame, at, height, text, kind, ink, color)


## Small sign at a right angle to the wall, readable along the pavement.
static func blade(
	sink: BuildSink, frame: Transform3D, x: float, y: float, height: float, text: String, look: int
) -> void:
	var width := width_of(text, height)
	var color := BOARDS[look % BOARDS.size()]
	var ink := INKS[look % 3]
	for side: float in [1.0, -1.0]:
		var turned := Transform3D(
			Basis(frame.basis.z * -side, frame.basis.y, frame.basis.x * side),
			frame * Vector3(x, y, 0.35 + width * 0.5)
		)
		write(sink, turned, Vector3(0.0, 0.0, 0.06), height, text, Kind.BACKLIT, ink, color)
	var case := sink.paint(color.darkened(0.35), Mat.PAINT, 110)
	ShapeKit.span(
		case,
		frame,
		Vector3(x - 0.055, y - height * 0.5 - 0.04, 0.32),
		Vector3(x + 0.055, y + height * 0.5 + 0.04, 0.38 + width),
		ShapeKit.ALL & ~ShapeKit.BACK
	)
	var arm := sink.paint(Mat.METAL_DARK, Mat.METAL, 110, 140)
	ShapeKit.beam(
		arm,
		frame * Vector3(x, y + height * 0.5 + 0.1, 0.0),
		frame * Vector3(x, y + height * 0.5 + 0.1, 0.35 + width),
		0.04,
		0.04
	)
