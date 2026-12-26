class_name Shell
extends RefCounted
## One box of a building: writes its walls with window grids, its roof and
## its collision into a sink. `y` values are heights above the frame origin.

const FRONT: int = 0
const RIGHT: int = 1
const BACK: int = 2
const LEFT: int = 3

var sink: BuildSink
## Base centre; z toward the street.
var xf: Transform3D
var width: float
var depth: float
var skin: int = Mat.STUCCO
var tint: Color = Color.WHITE
var random_seed: int = 0
## Target distance between windows.
var cell: float = 3.0
## Window style per side: front, right, back, left.
var looks: Array[int] = [0, 0, 0, 0]
## Optional split of the front: [cells, style, skin or -1, tint] from the left.
var front_groups: Array = []

var _sides: Array[Transform3D] = []
var _layer: int = 0
var _color: Color = Color.WHITE


static func create(
	to: BuildSink, frame: Transform3D, w: float, d: float, center_z: float, center_x: float = 0.0
) -> Shell:
	var shell := Shell.new()
	shell.sink = to
	shell.xf = frame.translated_local(Vector3(center_x, 0.0, center_z))
	shell.width = w
	shell.depth = d
	shell._sides = [
		shell.xf.translated_local(Vector3(0.0, 0.0, d * 0.5)),
		_turned(shell.xf, Vector3(w * 0.5, 0.0, 0.0), 1),
		_turned(shell.xf, Vector3(0.0, 0.0, -d * 0.5), 2),
		_turned(shell.xf, Vector3(-w * 0.5, 0.0, 0.0), 3),
	]
	return shell


func dress(wall: int, color: Color, seed_value: int, spacing: float = 3.0) -> Shell:
	skin = wall
	tint = color
	random_seed = seed_value & 255
	cell = spacing
	return self


func look(front: StringName, side: StringName, back: StringName = &"") -> Shell:
	var side_id := FacadeStyles.id(side)
	looks = [
		FacadeStyles.id(front), side_id, side_id if back == &"" else FacadeStyles.id(back), side_id
	]
	return self


## Closes the sides that touch a neighbour.
func party(right: bool, left: bool) -> Shell:
	if right:
		looks[RIGHT] = FacadeStyles.id(&"blind")
	if left:
		looks[LEFT] = FacadeStyles.id(&"blind")
	return self


## Frame of one side: x along the wall, z outward, origin at its bottom middle.
func side(index: int) -> Transform3D:
	return _sides[index]


func side_width(index: int) -> float:
	return width if index % 2 == 0 else depth


func cells(index: int = 0) -> int:
	return maxi(roundi(side_width(index) / cell), 1)


## Middle of a window column on a side, along its x.
func column(at: int, index: int = 0) -> float:
	var w := side_width(index)
	return -w * 0.5 + w / cells(index) * (at + 0.5)


## Writes `count` storeys of walls from height y; returns the height reached.
func storeys(y: float, count: int, height: float, grounded: bool = false) -> float:
	var top := y + count * height
	if not sink.is_base:
		return top
	for index in 4:
		if index == FRONT and not front_groups.is_empty():
			_grouped_front(y, count, height, grounded)
			continue
		_layer = skin
		_color = tint
		_wall(index, y, count, height, grounded, 0, cells(index), looks[index])
	return top


## Plain wall band without windows (parapets, plinths). Returns its top.
func band(y: float, height: float, wall: int = -1, color: Color = Color.WHITE) -> float:
	if sink.is_base:
		_layer = skin if wall < 0 else wall
		_color = tint if wall < 0 else color
		for index in 4:
			_wall(index, y, 1, height, false, 0, cells(index), FacadeStyles.id(&"blind"))
	return y + height


func solid(y0: float, y1: float) -> void:
	sink.block(xf.translated_local(Vector3(0.0, y0, 0.0)), Vector3(width, y1 - y0, depth))


## Flat roof with parapet; walls must end at y.
func flat_roof(
	y: float, parapet: float, color: Color, coping: Color, layer: int = Mat.ROOF_FLAT
) -> void:
	if not sink.is_base:
		return
	var at := xf.translated_local(Vector3(0.0, y, 0.0))
	var size := Vector2(width, depth)
	RoofKit.deck(sink.paint(color, layer), at, size, 0.02)
	if parapet <= 0.0:
		return
	if sink.is_far:
		band(y, parapet)
		return
	RoofKit.parapet(sink.paint(coping, skin), at, size, parapet, 0.22)


func gable_roof(
	y: float, pitch: float, color: Color, layer: int = Mat.ROOF_TILE, overhang: float = 0.5
) -> float:
	if not sink.is_base:
		return y + depth * 0.5 * pitch
	var at := xf.translated_local(Vector3(0.0, y, 0.0))
	var size := Vector2(width, depth)
	RoofKit.gable_walls(sink.paint(tint, skin), at, size, pitch)
	return y + RoofKit.gable(sink.paint(color, layer), at, size, pitch, overhang)


func hip_roof(
	y: float, pitch: float, color: Color, layer: int = Mat.ROOF_TILE, overhang: float = 0.6
) -> float:
	if not sink.is_base:
		return y + minf(width, depth) * 0.5 * pitch
	var at := xf.translated_local(Vector3(0.0, y, 0.0))
	return y + RoofKit.hip(sink.paint(color, layer), at, Vector2(width, depth), pitch, overhang)


func _grouped_front(y: float, count: int, height: float, grounded: bool) -> void:
	var from := 0
	for group: Array in front_groups:
		_layer = skin if group[2] < 0 else group[2]
		_color = tint if group[2] < 0 else group[3]
		_wall(0, y, count, height, grounded, from, group[0], group[1])
		from += group[0]


func _wall(
	index: int,
	y: float,
	rows: int,
	height: float,
	grounded: bool,
	from: int,
	count: int,
	style: int
) -> void:
	var top := y + rows * height
	var frame := _sides[index]
	var step := side_width(index) / cells(index)
	if index == FRONT and not front_groups.is_empty():
		var total := 0
		for group: Array in front_groups:
			total += group[0]
		step = width / total
	var x0 := -side_width(index) * 0.5 + from * step
	var x1 := x0 + count * step
	var batch := sink.facade
	batch.pen(_color, _layer, style, (random_seed + index * 37) & 255, 1 if grounded else 0)
	batch.uv2 = Vector2(step, height)
	batch.quad_n(
		frame * Vector3(x0, y, 0.0),
		frame * Vector3(x1, y, 0.0),
		frame * Vector3(x1, top, 0.0),
		frame * Vector3(x0, top, 0.0),
		frame.basis.z,
		Vector2(from, 0.0),
		Vector2(from + count, 0.0),
		Vector2(from + count, rows),
		Vector2(from, rows)
	)
	if grounded:
		batch.shade_last(0.55, 1.0)


static func _turned(frame: Transform3D, offset: Vector3, quarter: int) -> Transform3D:
	var at := frame * offset
	var b := frame.basis
	match quarter:
		1:
			return Transform3D(Basis(-b.z, b.y, b.x), at)
		2:
			return Transform3D(Basis(-b.x, b.y, -b.z), at)
	return Transform3D(Basis(b.z, b.y, -b.x), at)
