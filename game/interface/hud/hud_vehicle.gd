class_name HudVehicle
extends Control
## Speed, gear, revs, fuel and condition while driving.

const BOX := Vector2(300.0, 150.0)

var _speed: float = 0.0


func _init() -> void:
	custom_minimum_size = BOX
	size = BOX
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(delta: float) -> void:
	var car := Game.player.vehicle if Game.player != null else null
	visible = car != null
	if car == null:
		_speed = 0.0
		return
	_speed = lerpf(_speed, car.speed_kmh(), 1.0 - exp(-delta * 12.0))
	queue_redraw()


func _draw() -> void:
	var car := Game.player.vehicle if Game.player != null else null
	if car == null:
		return
	var font := UiFonts.display()
	var small := UiFonts.heading()
	_text(font, Vector2(0, 88), 200.0, "%d" % roundi(absf(_speed)), 84, UiPalette.IVORY)
	_text(small, Vector2(208, 88), 90.0, "km/h", 24, UiPalette.STEEL_300, false)
	var gear := "R" if car.gear < 0 else ("N" if car.gear == 0 else str(car.gear))
	_text(small, Vector2(208, 54), 60.0, gear, 34, UiPalette.SAND, false)
	_bar(Rect2(0, 100, 300, 8), car.rpm_ratio(), UiPalette.RUST_BRIGHT)
	var low := car.fuel < 0.15
	_bar(Rect2(32, 118, 112, 8), car.fuel, UiPalette.DANGER if low else UiPalette.SAND)
	var worn := car.health < 35.0
	var tint := UiPalette.DANGER if worn else UiPalette.TEAL_BRIGHT
	_bar(Rect2(188, 118, 112, 8), car.health / 100.0, tint)
	draw_texture_rect(UiIcons.texture(&"fuel"), Rect2(0, 110, 24, 24), false, UiPalette.IVORY_SOFT)
	draw_texture_rect(
		UiIcons.texture(&"repair"), Rect2(156, 110, 24, 24), false, UiPalette.IVORY_SOFT
	)


func _bar(box: Rect2, ratio: float, tint: Color) -> void:
	draw_rect(box, Color(UiPalette.DEEP, 0.82))
	var full := box.grow(-1.5)
	full.size.x *= clampf(ratio, 0.0, 1.0)
	draw_rect(full, tint)


func _text(
	font: Font, at: Vector2, width: float, text: String, side: int, tint: Color, right := true
) -> void:
	var align := HORIZONTAL_ALIGNMENT_RIGHT if right else HORIZONTAL_ALIGNMENT_LEFT
	draw_string(font, at + Vector2(2, 2), text, align, width, side, Color(UiPalette.DEEP, 0.8))
	draw_string(font, at, text, align, width, side, tint)
