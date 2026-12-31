class_name ChartFrame
extends Control
## Paper of a full page: steel tint, a faint graticule and the ticked double
## border that frames every nautical chart.

const INSET: float = 20.0
const BAND: float = 7.0
const TICK: float = 96.0
const GRID: float = 192.0

## 0 leaves only the border (over pictures).
var fill_alpha: float = 0.66
var grid_alpha: float = 0.04


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP


func _draw() -> void:
	if fill_alpha > 0.0:
		draw_rect(Rect2(Vector2.ZERO, size), Color(UiPalette.STEEL_900, fill_alpha))
	var line := Color(UiPalette.IVORY, grid_alpha)
	var thin := ChartStyleBox.hairline
	var x := GRID
	while grid_alpha > 0.0 and x < size.x:
		draw_rect(Rect2(x, INSET, thin, size.y - INSET * 2.0), line)
		x += GRID
	var y := GRID
	while grid_alpha > 0.0 and y < size.y:
		draw_rect(Rect2(INSET, y, size.x - INSET * 2.0, thin), line)
		y += GRID
	draw_border(self, Rect2(Vector2.ZERO, size).grow(-INSET), 0.55)


## The alternating black and white scale around a chart.
static func draw_border(canvas: CanvasItem, rect: Rect2, alpha: float) -> void:
	var thin := ChartStyleBox.hairline
	var ink := Color(UiPalette.IVORY, alpha)
	var soft := Color(UiPalette.IVORY, alpha * 0.55)
	for frame: Rect2 in [rect, rect.grow(-BAND)]:
		canvas.draw_rect(Rect2(frame.position, Vector2(frame.size.x, thin)), soft)
		canvas.draw_rect(Rect2(frame.position, Vector2(thin, frame.size.y)), soft)
		canvas.draw_rect(Rect2(frame.position.x, frame.end.y, frame.size.x, thin), soft)
		canvas.draw_rect(Rect2(frame.end.x, frame.position.y, thin, frame.size.y + thin), soft)
	var columns := maxi(roundi(rect.size.x / TICK) | 1, 3)
	var rows := maxi(roundi(rect.size.y / TICK) | 1, 3)
	var wide := rect.size.x / columns
	var tall := rect.size.y / rows
	var bar := BAND - 4.0
	for i in range(0, columns, 2):
		var x := rect.position.x + i * wide
		canvas.draw_rect(Rect2(x, rect.position.y + 2.0, wide, bar), ink)
		canvas.draw_rect(Rect2(x, rect.end.y - BAND + 2.0, wide, bar), ink)
	for i in range(0, rows, 2):
		var y := rect.position.y + i * tall
		canvas.draw_rect(Rect2(rect.position.x + 2.0, y, bar, tall), ink)
		canvas.draw_rect(Rect2(rect.end.x - BAND + 2.0, y, bar, tall), ink)
