class_name MenuActions
extends RefCounted
## Menu keys beyond Godot's own ui_* actions, added to the InputMap at run
## time. Players cannot rebind them: a menu must always answer.

const KEYS: Dictionary = {
	&"ui_tab_prev": [KEY_Q, KEY_PAGEUP],
	&"ui_tab_next": [KEY_E, KEY_PAGEDOWN],
	&"ui_option_a": [KEY_F],
	&"ui_option_b": [KEY_R],
	&"ui_zoom_in": [KEY_EQUAL, KEY_KP_ADD],
	&"ui_zoom_out": [KEY_MINUS, KEY_KP_SUBTRACT],
	&"ui_up": [KEY_W],
	&"ui_down": [KEY_S],
	&"ui_left": [KEY_A],
	&"ui_right": [KEY_D],
}
const BUTTONS: Dictionary = {
	&"ui_tab_prev": JOY_BUTTON_LEFT_SHOULDER,
	&"ui_tab_next": JOY_BUTTON_RIGHT_SHOULDER,
	&"ui_option_a": JOY_BUTTON_X,
	&"ui_option_b": JOY_BUTTON_Y,
}
const AXES: Dictionary = {
	&"ui_zoom_in": JOY_AXIS_TRIGGER_RIGHT,
	&"ui_zoom_out": JOY_AXIS_TRIGGER_LEFT,
}


## Safe to call more than once.
static func ensure() -> void:
	for action: StringName in KEYS:
		if not InputMap.has_action(action):
			InputMap.add_action(action, 0.4)
		for code: Key in KEYS[action]:
			var key := InputEventKey.new()
			key.physical_keycode = code
			_add(action, key)
	for action: StringName in BUTTONS:
		var button := InputEventJoypadButton.new()
		button.button_index = BUTTONS[action]
		_add(action, button)
	for action: StringName in AXES:
		var axis := InputEventJoypadMotion.new()
		axis.axis = AXES[action]
		axis.axis_value = 1.0
		_add(action, axis)


static func _add(action: StringName, event: InputEvent) -> void:
	event.device = -1
	if not InputMap.action_has_event(action, event):
		InputMap.action_add_event(action, event)


## Acts as if the player had pressed the key of an action (mouse clicks on
## the hints of the footer).
static func send(action: StringName) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventAction.new()
		event.action = action
		event.pressed = pressed
		Input.parse_input_event(event)
