class_name MissionOverlay
extends CanvasLayer
## What missions draw over the game: fades, letterbox, title cards, meters
## (cargo, air, suspicion, time) and the built-in dialogue box.

const BAR_HEIGHT: float = 96.0
const METER_WIDTH: float = 330.0

var dialogue: MissionDialoguePanel
var viewfinder: MissionViewfinder

var _fade: ColorRect
var _top_bar: ColorRect
var _bottom_bar: ColorRect
var _title: Label
var _subtitle: Label
var _title_box: Control
var _meter: Control
var _meter_label: Label
var _meter_ratio: float = -1.0
var _flash: Label
var _flash_tween: Tween
var _fade_tween: Tween
var _bar_tween: Tween


func _ready() -> void:
	layer = 6
	_build_bars()
	_build_title()
	_build_meter()
	viewfinder = MissionViewfinder.new()
	add_child(viewfinder)
	dialogue = MissionDialoguePanel.new()
	add_child(dialogue)
	_fade = ColorRect.new()
	_fade.color = Color(ChartStyle.NIGHT, 0.0)
	_fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_fade)


func fade_out(seconds: float) -> void:
	_start_fade(1.0, seconds)
	await get_tree().create_timer(seconds, true, false, true).timeout


func fade_in(seconds: float) -> void:
	_start_fade(0.0, seconds)


func set_letterbox(on: bool) -> void:
	if _bar_tween != null:
		_bar_tween.kill()
	_bar_tween = create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC)
	_bar_tween.tween_property(_top_bar, "position:y", 0.0 if on else -BAR_HEIGHT, 0.35)
	var height := get_viewport().get_visible_rect().size.y
	_bar_tween.tween_property(
		_bottom_bar, "position:y", height - BAR_HEIGHT if on else height, 0.35
	)


## Big title when a mission starts or ends.
func show_title(title: String, subtitle: String) -> void:
	_title.text = title
	_subtitle.text = subtitle
	_title_box.modulate.a = 0.0
	_title_box.queue_redraw()
	var tween := create_tween()
	tween.tween_property(_title_box, "modulate:a", 1.0, 0.5)
	tween.tween_interval(3.0)
	tween.tween_property(_title_box, "modulate:a", 0.0, 0.8)


## Countdown numbers and other single words.
func flash_text(text: String) -> void:
	_flash.text = text
	_flash.modulate.a = 1.0
	if _flash_tween != null:
		_flash_tween.kill()
	_flash_tween = create_tween()
	_flash_tween.tween_property(_flash, "modulate:a", 0.0, 0.95).set_ease(Tween.EASE_IN)


## ratio 0..1; a negative ratio hides the meter.
func set_meter(label: String, ratio: float) -> void:
	_meter_ratio = clampf(ratio, 0.0, 1.0)
	_meter.visible = ratio >= 0.0
	_meter_label.text = label
	_meter.queue_redraw()


func _start_fade(target: float, seconds: float) -> void:
	if _fade_tween != null:
		_fade_tween.kill()
	_fade_tween = create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_fade_tween.tween_property(_fade, "color:a", target, seconds)


func _build_bars() -> void:
	_top_bar = ColorRect.new()
	_bottom_bar = ColorRect.new()
	for bar: ColorRect in [_top_bar, _bottom_bar]:
		bar.color = ChartStyle.NIGHT
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bar.size = Vector2(4096.0, BAR_HEIGHT)
		add_child(bar)
	_top_bar.position = Vector2(0.0, -BAR_HEIGHT)
	_bottom_bar.position = Vector2(0.0, 4096.0)


func _build_title() -> void:
	_title_box = Control.new()
	_title_box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_title_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_title_box.modulate.a = 0.0
	_title_box.draw.connect(_draw_title)
	add_child(_title_box)
	_subtitle = ChartStyle.label(24, ChartStyle.SAND)
	_subtitle.uppercase = true
	_subtitle.position = Vector2(118.0, 366.0)
	_title = ChartStyle.label(62)
	_title.position = Vector2(114.0, 392.0)
	_title_box.add_child(_subtitle)
	_title_box.add_child(_title)
	_flash = ChartStyle.label(150)
	_flash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_flash.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_flash.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_flash.modulate.a = 0.0
	add_child(_flash)


func _draw_title() -> void:
	_title_box.draw_rect(Rect2(88.0, 370.0, 8.0, 104.0), ChartStyle.RUST)
	for i in 9:
		var tone := ChartStyle.IVORY if i % 2 == 0 else ChartStyle.RUST
		_title_box.draw_rect(Rect2(116.0 + i * 46.0, 484.0, 46.0, 4.0), tone)


func _build_meter() -> void:
	_meter = Control.new()
	_meter.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_meter.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_meter.visible = false
	_meter.draw.connect(_draw_meter)
	add_child(_meter)
	_meter_label = ChartStyle.label(22)
	_meter_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_meter_label.position = Vector2(-METER_WIDTH * 0.5, 50.0)
	_meter_label.size = Vector2(METER_WIDTH, 28.0)
	_meter.add_child(_meter_label)


func _draw_meter() -> void:
	var frame := Rect2(-METER_WIDTH * 0.5, 84.0, METER_WIDTH, 12.0)
	_meter.draw_rect(frame.grow(3.0), Color(ChartStyle.NIGHT, 0.8))
	var fill := frame
	fill.size.x *= _meter_ratio
	_meter.draw_rect(fill, ChartStyle.SEA.lerp(ChartStyle.RUST, 1.0 - _meter_ratio))
	for i in range(1, 10):
		var x := frame.position.x + frame.size.x * i / 10.0
		_meter.draw_line(
			Vector2(x, frame.position.y), Vector2(x, frame.end.y), Color(ChartStyle.NIGHT, 0.6), 1.0
		)
