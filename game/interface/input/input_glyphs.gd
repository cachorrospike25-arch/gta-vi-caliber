class_name InputGlyphs
extends RefCounted
## Knows which device the player is using and how to draw an action's button
## for it. InterfaceRoot feeds it every input event through observe().


class Bus:
	extends RefCounted
	signal changed


const KEYBOARD: StringName = &"keyboard"
const GAMEPAD: StringName = &"gamepad"
const KEY_NAMES: Dictionary = {
	KEY_SPACE: "Espaço",
	KEY_ESCAPE: "Esc",
	KEY_ENTER: "Enter",
	KEY_KP_ENTER: "Enter",
	KEY_TAB: "Tab",
	KEY_BACKSPACE: "Apagar",
	KEY_SHIFT: "Shift",
	KEY_CTRL: "Ctrl",
	KEY_ALT: "Alt",
	KEY_CAPSLOCK: "Caps",
	KEY_UP: "Cima",
	KEY_DOWN: "Baixo",
	KEY_LEFT: "Esq.",
	KEY_RIGHT: "Dir.",
	KEY_DELETE: "Del",
	KEY_INSERT: "Ins",
	KEY_HOME: "Home",
	KEY_END: "End",
	KEY_PAGEUP: "Pg Up",
	KEY_PAGEDOWN: "Pg Dn",
	KEY_PERIOD: ".",
	KEY_COMMA: ",",
	KEY_MINUS: "-",
	KEY_EQUAL: "=",
	KEY_KP_ADD: "Num +",
	KEY_KP_SUBTRACT: "Num -",
}
const PAD_NAMES: Dictionary = {
	&"xbox":
	{
		0: "A",
		1: "B",
		2: "X",
		3: "Y",
		4: "View",
		6: "Menu",
		7: "L3",
		8: "R3",
		9: "LB",
		10: "RB",
		11: "D-pad cima",
		12: "D-pad baixo",
		13: "D-pad esq.",
		14: "D-pad dir."
	},
	&"playstation":
	{
		0: "Cruz",
		1: "Círculo",
		2: "Quadrado",
		3: "Triângulo",
		4: "Share",
		6: "Options",
		7: "L3",
		8: "R3",
		9: "L1",
		10: "R1",
		11: "D-pad cima",
		12: "D-pad baixo",
		13: "D-pad esq.",
		14: "D-pad dir."
	},
}
const AXIS_NAMES: Dictionary = {
	0: "Analógico E",
	1: "Analógico E",
	2: "Analógico D",
	3: "Analógico D",
	4: "LT",
	5: "RT",
}

static var bus: Bus = Bus.new()
static var device: StringName = KEYBOARD
static var pad_style: StringName = &"xbox"
## True while the pointer is the thing being used (hover may take focus).
static var pointer_active: bool = true


static func observe(event: InputEvent) -> void:
	var next := device
	if event is InputEventKey or event is InputEventMouse:
		next = KEYBOARD
		pointer_active = event is InputEventMouse
	elif event is InputEventJoypadButton:
		next = GAMEPAD
		pointer_active = false
	elif event is InputEventJoypadMotion:
		if absf((event as InputEventJoypadMotion).axis_value) < 0.5:
			return
		next = GAMEPAD
		pointer_active = false
	if next != device:
		device = next
		if next == GAMEPAD:
			pad_style = _style_of(Input.get_joy_name(event.device))
		bus.changed.emit()


## Call after rebinding so prompts redraw.
static func refresh() -> void:
	bus.changed.emit()


static func is_gamepad() -> bool:
	return device == GAMEPAD


## {"type": &"key" | &"pad" | &"icon" | &"none", "text", "icon", "button"}
static func describe(action: StringName) -> Dictionary:
	if not InputMap.has_action(action):
		return {"type": &"none", "text": "", "icon": &"", "button": -1}
	var events := InputMap.action_get_events(action)
	for event in events:
		if is_gamepad() == is_pad_event(event):
			return describe_event(event)
	return {"type": &"none", "text": "-", "icon": &"", "button": -1}


static func describe_event(event: InputEvent) -> Dictionary:
	var result := {"type": &"key", "text": "", "icon": &"", "button": -1}
	if event is InputEventMouseButton:
		var icons := {
			MOUSE_BUTTON_LEFT: &"mouse_left",
			MOUSE_BUTTON_RIGHT: &"mouse_right",
			MOUSE_BUTTON_MIDDLE: &"mouse_wheel",
			MOUSE_BUTTON_WHEEL_UP: &"mouse_wheel",
			MOUSE_BUTTON_WHEEL_DOWN: &"mouse_wheel",
		}
		var index := (event as InputEventMouseButton).button_index
		if icons.has(index):
			result["type"] = &"icon"
			result["icon"] = icons[index]
		result["text"] = event_name(event)
	elif event is InputEventJoypadButton:
		result["type"] = &"pad"
		result["button"] = int((event as InputEventJoypadButton).button_index)
		result["text"] = event_name(event)
	elif event is InputEventJoypadMotion:
		result["type"] = &"pad"
		result["text"] = event_name(event)
	else:
		result["text"] = event_name(event)
	return result


## Readable name of one binding ("Espaço", "Mouse esquerdo", "RT").
static func event_name(event: InputEvent) -> String:
	if event is InputEventKey:
		return _key_name(event)
	if event is InputEventMouseButton:
		match (event as InputEventMouseButton).button_index:
			MOUSE_BUTTON_LEFT:
				return "Mouse esquerdo"
			MOUSE_BUTTON_RIGHT:
				return "Mouse direito"
			MOUSE_BUTTON_MIDDLE:
				return "Mouse meio"
			MOUSE_BUTTON_WHEEL_UP:
				return "Roda para cima"
			MOUSE_BUTTON_WHEEL_DOWN:
				return "Roda para baixo"
		return "Mouse %d" % (event as InputEventMouseButton).button_index
	if event is InputEventJoypadButton:
		var index := int((event as InputEventJoypadButton).button_index)
		return PAD_NAMES[pad_style].get(index, "Botão %d" % index)
	if event is InputEventJoypadMotion:
		return AXIS_NAMES.get(int((event as InputEventJoypadMotion).axis), "Eixo")
	return ""


static func is_pad_event(event: InputEvent) -> bool:
	return event is InputEventJoypadButton or event is InputEventJoypadMotion


static func _key_name(event: InputEventKey) -> String:
	var code := event.keycode
	if code == KEY_NONE:
		code = event.physical_keycode
		if not KEY_NAMES.has(code) and DisplayServer.get_name() != "headless":
			var local := DisplayServer.keyboard_get_keycode_from_physical(code)
			if local != KEY_NONE:
				code = local
	if KEY_NAMES.has(code):
		return KEY_NAMES[code]
	return OS.get_keycode_string(code)


static func _style_of(joy_name: String) -> StringName:
	var lower := joy_name.to_lower()
	for mark: String in ["ps3", "ps4", "ps5", "playstation", "dualshock", "dualsense", "sony"]:
		if lower.contains(mark):
			return &"playstation"
	return &"xbox"
