class_name MissionViewfinder
extends Control
## Camera view for photo objectives: frame, thirds, focus marks and the
## caption of what the lens sees. Drawn only while the camera is raised.

const FRAME := Vector2(1240.0, 780.0)

var caption: String = ""
## 0..1: how good the framing is right now.
var focus: float = 0.0

var _flash: float = 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	hide()


func show_view(text: String, focus_ratio: float) -> void:
	caption = text
	focus = focus_ratio
	show()
	queue_redraw()


func flash() -> void:
	_flash = 1.0
	queue_redraw()


func _process(delta: float) -> void:
	if _flash > 0.0:
		_flash = maxf(_flash - delta * 3.5, 0.0)
		queue_redraw()


func _draw() -> void:
	var frame := Rect2((size - FRAME) * 0.5, FRAME)
	var shade := Color(ChartStyle.NIGHT, 0.62)
	draw_rect(Rect2(0.0, 0.0, size.x, frame.position.y), shade)
	draw_rect(Rect2(0.0, frame.end.y, size.x, size.y - frame.end.y), shade)
	draw_rect(Rect2(0.0, frame.position.y, frame.position.x, FRAME.y), shade)
	draw_rect(Rect2(frame.end.x, frame.position.y, size.x - frame.end.x, FRAME.y), shade)
	draw_rect(frame, Color(ChartStyle.IVORY, 0.7), false, 2.0)
	for i in [1.0, 2.0]:
		var x: float = frame.position.x + FRAME.x * i / 3.0
		var y: float = frame.position.y + FRAME.y * i / 3.0
		var tone := Color(ChartStyle.IVORY, 0.18)
		draw_line(Vector2(x, frame.position.y), Vector2(x, frame.end.y), tone, 1.0)
		draw_line(Vector2(frame.position.x, y), Vector2(frame.end.x, y), tone, 1.0)
	_draw_focus(frame.get_center())
	var font := get_theme_default_font()
	var at := Vector2(frame.position.x + 24.0, frame.end.y - 26.0)
	draw_string(font, at, caption, HORIZONTAL_ALIGNMENT_LEFT, FRAME.x - 48.0, 24, ChartStyle.IVORY)
	if _flash > 0.0:
		draw_rect(Rect2(Vector2.ZERO, size), Color(1.0, 1.0, 1.0, _flash * 0.85))


func _draw_focus(center: Vector2) -> void:
	var tone := ChartStyle.IVORY.lerp(ChartStyle.SEA, focus)
	var reach := lerpf(120.0, 74.0, focus)
	for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
		var at := center + corner * reach
		draw_line(at, at - Vector2(corner.x * 26.0, 0.0), tone, 3.0)
		draw_line(at, at - Vector2(0.0, corner.y * 26.0), tone, 3.0)
