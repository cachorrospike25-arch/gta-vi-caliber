class_name KeyGlyph
extends Control
## Draws the button of an input action for the device in use: a key cap, a
## mouse with the pressed part filled, or a gamepad button.

## Colours of the four face buttons, by button index (green, red, blue, sand).
const FACE_TINTS: Dictionary = {
	0: Color("7fc08a"), 1: Color("e0735a"), 2: Color("6fa8dc"), 3: Color("e8c65a")
}

var action: StringName = &"":
	set(value):
		action = value
		_refresh()
var glyph_height: float = 34.0:
	set(value):
		glyph_height = value
		_refresh()
## When set, this event is shown instead of the action's binding.
var fixed_event: InputEvent = null:
	set(value):
		fixed_event = value
		_refresh()

var _info: Dictionary = {}


static func create(action_name: StringName, height: float = 34.0) -> KeyGlyph:
	var glyph := KeyGlyph.new()
	glyph.glyph_height = height
	glyph.action = action_name
	glyph.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	glyph.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return glyph


func _ready() -> void:
	InputGlyphs.bus.changed.connect(_refresh)
	_refresh()


func _refresh() -> void:
	_info = (
		InputGlyphs.describe_event(fixed_event)
		if fixed_event != null
		else InputGlyphs.describe(action)
	)
	custom_minimum_size = Vector2(_width(), glyph_height)
	queue_redraw()


func _font_size() -> int:
	return roundi(glyph_height * 0.62)


func _width() -> float:
	match _info.get("type", &"none"):
		&"icon":
			return glyph_height
		&"pad":
			if _is_round():
				return glyph_height
	var text: String = _info.get("text", "")
	var wide := UiFonts.heading().get_string_size(
		text, HORIZONTAL_ALIGNMENT_LEFT, -1, _font_size()
	)
	return maxf(glyph_height, wide.x + glyph_height * 0.55)


func _is_round() -> bool:
	return int(_info.get("button", -1)) in [0, 1, 2, 3]


func _draw() -> void:
	var box := Rect2(Vector2(0.0, (size.y - glyph_height) * 0.5), Vector2(_width(), glyph_height))
	match _info.get("type", &"none"):
		&"icon":
			draw_texture_rect(UiIcons.texture(_info["icon"]), box, false, UiPalette.IVORY)
		&"pad":
			if _is_round():
				_draw_face(box)
			else:
				_draw_cap(box, UiPalette.STEEL_500, UiPalette.IVORY)
		&"key":
			_draw_cap(box, UiPalette.IVORY, UiPalette.STEEL_900)


func _draw_cap(box: Rect2, fill: Color, ink: Color) -> void:
	draw_rect(box, fill)
	# A darker lower edge gives the cap its thickness.
	var edge := glyph_height * 0.1
	draw_rect(Rect2(box.position.x, box.end.y - edge, box.size.x, edge), fill.darkened(0.35))
	_draw_centered(_info["text"], Rect2(box.position, box.size - Vector2(0, edge)), ink)


func _draw_face(box: Rect2) -> void:
	var center := box.get_center()
	var radius := glyph_height * 0.5
	var tint: Color = FACE_TINTS[_info["button"]]
	draw_circle(center, radius, UiPalette.DEEP, true, -1.0, true)
	draw_arc(center, radius - 1.5, 0.0, TAU, 32, tint, 2.0, true)
	if InputGlyphs.pad_style != &"playstation":
		_draw_centered(_info["text"], box, tint)
		return
	var r := radius * 0.42
	match int(_info["button"]):
		0:
			draw_line(center - Vector2(r, r), center + Vector2(r, r), tint, 2.5, true)
			draw_line(center + Vector2(-r, r), center + Vector2(r, -r), tint, 2.5, true)
		1:
			draw_arc(center, r * 1.1, 0.0, TAU, 24, tint, 2.5, true)
		2:
			draw_rect(Rect2(center - Vector2(r, r), Vector2(r, r) * 2.0), tint, false, 2.5)
		3:
			var top := center + Vector2(0.0, -r * 1.15)
			var left := center + Vector2(-r * 1.1, r * 0.75)
			var right := center + Vector2(r * 1.1, r * 0.75)
			draw_polyline(PackedVector2Array([top, right, left, top]), tint, 2.5, true)


func _draw_centered(text: String, box: Rect2, ink: Color) -> void:
	var font := UiFonts.heading()
	var font_size := _font_size()
	var ascent := font.get_ascent(font_size)
	var height := font.get_height(font_size)
	var baseline := box.position.y + (box.size.y - height) * 0.5 + ascent
	draw_string(
		font,
		Vector2(box.position.x, baseline),
		text,
		HORIZONTAL_ALIGNMENT_CENTER,
		box.size.x,
		font_size,
		ink
	)
