class_name ChartStyle
extends RefCounted
## Look of the mission interface: nautical sign over a sea chart. Ivory on
## steel blue, rust accents, straight corners, the ticked border of a chart.
## Colours come from docs/GDD.md.

const STEEL := Color("2B3A46")
const RUST := Color("B5532A")
const SAND := Color("E6CFA3")
const SEA := Color("3FA7A0")
const IVORY := Color("F3EDE0")
const NIGHT := Color("131B22")


static func label(size: int, color: Color = IVORY) -> Label:
	var result := Label.new()
	result.add_theme_font_size_override("font_size", size)
	result.add_theme_color_override("font_color", color)
	result.add_theme_color_override("font_shadow_color", Color(NIGHT, 0.7))
	result.add_theme_constant_override("shadow_offset_x", 1)
	result.add_theme_constant_override("shadow_offset_y", 2)
	result.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return result


## Panel with the alternating scale that borders every sea chart.
static func draw_chart_frame(canvas: CanvasItem, rect: Rect2, fill: Color, accent: Color) -> void:
	canvas.draw_rect(rect, fill)
	canvas.draw_rect(rect.grow(-7.0), Color(IVORY, 0.16), false, 1.0)
	var step := 46.0
	var count := int(rect.size.x / step)
	for i in count + 1:
		var x := rect.position.x + i * step
		var width := minf(step, rect.end.x - x)
		var tone := Color(IVORY, 0.85) if i % 2 == 0 else Color(accent, 0.95)
		canvas.draw_rect(Rect2(x, rect.position.y - 4.0, width, 4.0), tone)
	canvas.draw_rect(Rect2(rect.position.x, rect.position.y - 4.0, 5.0, rect.size.y + 4.0), accent)
