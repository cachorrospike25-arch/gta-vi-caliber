class_name HintBar
extends HBoxContainer
## Row of "key: what it does" at the foot of a page. With the mouse the
## entries are buttons that press the same key.


func _init() -> void:
	add_theme_constant_override("separation", 34)
	custom_minimum_size.y = 40.0
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## list: [[action or Array of actions, text], ...]
func show_hints(list: Array) -> void:
	UiKit.clear(self)
	for entry: Array in list:
		var actions: Array = entry[0] if entry[0] is Array else [entry[0]]
		add_child(_chip(actions, entry[1]))


func _chip(actions: Array, text: String) -> Control:
	var row := UiKit.hbox(6)
	for action: StringName in actions:
		row.add_child(KeyGlyph.create(action, 30.0))
	row.add_child(UiKit.spacer(4.0))
	var label := UiKit.label(text, &"Small")
	label.add_theme_color_override("font_color", UiPalette.IVORY_SOFT)
	row.add_child(label)
	row.mouse_filter = Control.MOUSE_FILTER_STOP
	row.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	row.gui_input.connect(
		func(event: InputEvent) -> void:
			var click := event as InputEventMouseButton
			if click != null and click.pressed and click.button_index == MOUSE_BUTTON_LEFT:
				MenuActions.send.call_deferred(actions[0])
	)
	return row
