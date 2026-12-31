class_name Hud
extends Control
## Arranges the parts of the heads-up display inside the safe area. The
## parts read the game themselves; this node only shows and hides them.

var marks: MapMarks
var messages: HudMessages
var reticle: HudReticle

var _frame: MarginContainer
var _gauges: Array[Control] = []
var _fps: Label


func _init(shared_marks: MapMarks) -> void:
	marks = shared_marks
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _ready() -> void:
	reticle = HudReticle.new()
	add_child(UiKit.full_rect(reticle))
	_frame = MarginContainer.new()
	_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(UiKit.full_rect(_frame))
	var space := Control.new()
	space.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_frame.add_child(space)
	var chart := UiKit.vbox(8, [HudMinimap.new(marks), HudVitals.new()])
	_corner(space, chart, Control.PRESET_BOTTOM_LEFT)
	_corner(space, HudStatus.new(), Control.PRESET_TOP_RIGHT)
	_corner(space, HudVehicle.new(), Control.PRESET_BOTTOM_RIGHT)
	messages = HudMessages.new()
	space.add_child(UiKit.full_rect(messages))
	_fps = UiKit.label("", &"Small")
	_corner(space, _fps, Control.PRESET_CENTER_TOP)
	Settings.changed.connect(func(_key: StringName, _value: Variant) -> void: _apply_settings())
	_apply_settings()


func _corner(space: Control, control: Control, preset: Control.LayoutPreset) -> void:
	space.add_child(control)
	control.set_anchors_and_offsets_preset(preset, Control.PRESET_MODE_MINSIZE)
	var right := preset in [Control.PRESET_TOP_RIGHT, Control.PRESET_BOTTOM_RIGHT]
	var below := preset in [Control.PRESET_BOTTOM_LEFT, Control.PRESET_BOTTOM_RIGHT]
	control.grow_horizontal = (
		Control.GROW_DIRECTION_BEGIN if right else Control.GROW_DIRECTION_END
	)
	control.grow_vertical = Control.GROW_DIRECTION_BEGIN if below else Control.GROW_DIRECTION_END
	_gauges.append(control)


## Only words stay during cutscenes.
func set_cinematic(on: bool) -> void:
	reticle.visible = not on
	messages.set_cinematic(on)
	for gauge in _gauges:
		gauge.modulate.a = 0.0 if on else 1.0


func _apply_settings() -> void:
	var edge := 18 + roundi(float(UiPrefs.read(&"hud_safe_area")) * 1080.0)
	for side: String in ["left", "right", "top", "bottom"]:
		_frame.add_theme_constant_override("margin_" + side, edge)
	_fps.visible = bool(Settings.value(&"show_fps"))


func _process(_delta: float) -> void:
	if _fps.visible:
		_fps.text = "%d qps" % Engine.get_frames_per_second()
