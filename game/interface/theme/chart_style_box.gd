class_name ChartStyleBox
extends StyleBox
## Panel frame drawn like the border of a navigation chart: flat fill, one or
## two hairlines, corner ticks and an optional coloured edge. Straight corners
## everywhere. Hairlines are always exactly one physical pixel.

## Virtual size of one physical pixel; InterfaceRoot updates it on resize.
static var hairline: float = 1.0

@export var fill: Color = Color.TRANSPARENT
## When not transparent, the fill fades to this colour at the bottom.
@export var fill_to: Color = Color.TRANSPARENT
@export var line: Color = Color.TRANSPARENT
@export var line_width: float = 1.0
## Second line, `inner_gap` units inside the first.
@export var inner_line: Color = Color.TRANSPARENT
@export var inner_gap: float = 5.0
@export var ticks: Color = Color.TRANSPARENT
@export var tick_length: float = 12.0
@export var accent: Color = Color.TRANSPARENT
@export var accent_side: Side = SIDE_LEFT
@export var accent_width: float = 4.0


static func make(fill_color: Color, line_color: Color = Color.TRANSPARENT) -> ChartStyleBox:
	var box := ChartStyleBox.new()
	box.fill = fill_color
	box.line = line_color
	return box


func with_margins(horizontal: float, vertical: float) -> ChartStyleBox:
	content_margin_left = horizontal
	content_margin_right = horizontal
	content_margin_top = vertical
	content_margin_bottom = vertical
	return self


func with_accent(color: Color, side: Side = SIDE_LEFT, width: float = 4.0) -> ChartStyleBox:
	accent = color
	accent_side = side
	accent_width = width
	return self


func with_ticks(color: Color, length: float = 12.0) -> ChartStyleBox:
	ticks = color
	tick_length = length
	return self


func with_inner(color: Color, gap: float = 5.0) -> ChartStyleBox:
	inner_line = color
	inner_gap = gap
	return self


func _draw(canvas: RID, rect: Rect2) -> void:
	_draw_fill(canvas, rect)
	if inner_line.a > 0.0:
		_draw_outline(canvas, rect.grow(-inner_gap), inner_line, hairline)
	if line.a > 0.0:
		_draw_outline(canvas, rect, line, maxf(line_width, 1.0) * hairline)
	if ticks.a > 0.0:
		_draw_ticks(canvas, rect)
	if accent.a > 0.0:
		RenderingServer.canvas_item_add_rect(canvas, _accent_rect(rect), accent)


func _draw_fill(canvas: RID, rect: Rect2) -> void:
	if fill.a <= 0.0 and fill_to.a <= 0.0:
		return
	if fill_to.a <= 0.0:
		RenderingServer.canvas_item_add_rect(canvas, rect, fill)
		return
	var corners := PackedVector2Array(
		[
			rect.position,
			Vector2(rect.end.x, rect.position.y),
			rect.end,
			Vector2(rect.position.x, rect.end.y)
		]
	)
	var colors := PackedColorArray([fill, fill, fill_to, fill_to])
	RenderingServer.canvas_item_add_polygon(canvas, corners, colors)


func _draw_outline(canvas: RID, rect: Rect2, color: Color, width: float) -> void:
	var low := rect.position
	var size := rect.size
	for side: Rect2 in [
		Rect2(low, Vector2(size.x, width)),
		Rect2(Vector2(low.x, rect.end.y - width), Vector2(size.x, width)),
		Rect2(Vector2(low.x, low.y + width), Vector2(width, size.y - width * 2.0)),
		Rect2(Vector2(rect.end.x - width, low.y + width), Vector2(width, size.y - width * 2.0)),
	]:
		RenderingServer.canvas_item_add_rect(canvas, side, color)


## Short thick strokes on the four corners, outside the hairline.
func _draw_ticks(canvas: RID, rect: Rect2) -> void:
	var thick := 2.0 * hairline
	var length := minf(tick_length, minf(rect.size.x, rect.size.y) * 0.4)
	for corner in 4:
		var right := corner % 2 == 1
		var bottom := corner >= 2
		var x := rect.end.x if right else rect.position.x
		var y := rect.end.y if bottom else rect.position.y
		var from_x := x - length + thick if right else x - thick
		var from_y := y - length + thick if bottom else y - thick
		var row := y if bottom else y - thick
		var column := x if right else x - thick
		RenderingServer.canvas_item_add_rect(
			canvas, Rect2(from_x, row, length, thick), ticks
		)
		RenderingServer.canvas_item_add_rect(
			canvas, Rect2(column, from_y, thick, length), ticks
		)


func _accent_rect(rect: Rect2) -> Rect2:
	match accent_side:
		SIDE_LEFT:
			return Rect2(rect.position, Vector2(accent_width, rect.size.y))
		SIDE_RIGHT:
			return Rect2(
				Vector2(rect.end.x - accent_width, rect.position.y),
				Vector2(accent_width, rect.size.y)
			)
		SIDE_TOP:
			return Rect2(rect.position, Vector2(rect.size.x, accent_width))
	return Rect2(
		Vector2(rect.position.x, rect.end.y - accent_width), Vector2(rect.size.x, accent_width)
	)
