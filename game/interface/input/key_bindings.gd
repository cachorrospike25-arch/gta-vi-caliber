class_name KeyBindings
extends RefCounted
## Changes the key or mouse button of an action. Gamepad buttons stay as they
## are. Changes live in the &"bindings" option as {action: "key:87"} and are
## applied to the InputMap at start.

enum Use { FOOT, VEHICLE, BOTH }

## Every action the player may change, in the order of the options page.
const ACTIONS: Array = [
	[&"move_forward", "Andar para a frente", Use.FOOT],
	[&"move_back", "Andar para trás", Use.FOOT],
	[&"move_left", "Esquerda", Use.BOTH],
	[&"move_right", "Direita", Use.BOTH],
	[&"sprint", "Correr", Use.FOOT],
	[&"jump", "Pular, escalar", Use.FOOT],
	[&"crouch", "Agachar", Use.FOOT],
	[&"interact", "Interagir", Use.BOTH],
	[&"enter_vehicle", "Entrar e sair de veículo", Use.BOTH],
	[&"look_behind", "Olhar para trás", Use.BOTH],
	[&"aim", "Mirar", Use.BOTH],
	[&"fire", "Usar o que está na mão", Use.BOTH],
	[&"reload", "Recarregar", Use.FOOT],
	[&"melee", "Golpe", Use.FOOT],
	[&"use_quick_item", "Item rápido", Use.BOTH],
	[&"throttle", "Acelerar", Use.VEHICLE],
	[&"brake", "Frear e dar ré", Use.VEHICLE],
	[&"handbrake", "Freio de mão", Use.VEHICLE],
	[&"horn", "Buzina", Use.VEHICLE],
	[&"headlights", "Faróis", Use.VEHICLE],
	[&"camera_mode", "Câmera do veículo", Use.VEHICLE],
	[&"radio_next", "Trocar a estação", Use.VEHICLE],
	[&"map", "Mapa", Use.BOTH],
	[&"inventory", "Inventário", Use.BOTH],
	[&"phone", "Diário de missões", Use.BOTH],
]


## Puts the stored changes into the InputMap.
static func restore() -> void:
	var stored: Dictionary = UiPrefs.read(&"bindings")
	for row: Array in ACTIONS:
		var event := decode(String(stored.get(String(row[0]), "")))
		if event != null:
			_replace(row[0], event)


## Gives the action a new key. An action of the same situation that already
## had it receives the old key in exchange; returns that action or &"".
static func assign(action: StringName, event: InputEvent) -> StringName:
	var code := encode(event)
	if code == "":
		return &""
	var stored: Dictionary = (UiPrefs.read(&"bindings") as Dictionary).duplicate()
	var before := current(action)
	var other := holder(action, event)
	_replace(action, decode(code))
	stored[String(action)] = code
	if other != &"" and before != null:
		_replace(other, before)
		stored[String(other)] = encode(before)
	Settings.set_value(&"bindings", stored)
	return other


## Back to the keys of the project.
static func reset() -> void:
	for row: Array in ACTIONS:
		_clear(row[0])
		var defaults: Dictionary = ProjectSettings.get_setting("input/%s" % row[0])
		for event: InputEvent in defaults["events"]:
			if encode(event) != "":
				InputMap.action_add_event(row[0], event)
	Settings.set_value(&"bindings", {})


## The key or mouse button in use now.
static func current(action: StringName) -> InputEvent:
	for event in InputMap.action_get_events(action):
		if encode(event) != "":
			return event
	return null


## Which other action uses this event while `action` can also be used.
static func holder(action: StringName, event: InputEvent) -> StringName:
	var code := encode(event)
	var use := _use_of(action)
	for row: Array in ACTIONS:
		var clashes: bool = use == Use.BOTH or row[2] == Use.BOTH or row[2] == use
		if row[0] == action or not clashes:
			continue
		for bound in InputMap.action_get_events(row[0]):
			if encode(bound) == code:
				return row[0]
	return &""


## Text for the settings file; empty for events that cannot be assigned.
static func encode(event: InputEvent) -> String:
	if event is InputEventKey:
		var key := event as InputEventKey
		return "key:%d" % (key.physical_keycode if key.physical_keycode != 0 else key.keycode)
	if event is InputEventMouseButton:
		return "mouse:%d" % (event as InputEventMouseButton).button_index
	return ""


static func decode(code: String) -> InputEvent:
	var number := code.get_slice(":", 1).to_int()
	if number <= 0:
		return null
	if code.begins_with("key:"):
		var key := InputEventKey.new()
		key.physical_keycode = number as Key
		key.device = -1
		return key
	if code.begins_with("mouse:"):
		var button := InputEventMouseButton.new()
		button.button_index = number as MouseButton
		button.device = -1
		return button
	return null


static func _use_of(action: StringName) -> Use:
	for row: Array in ACTIONS:
		if row[0] == action:
			return row[2]
	return Use.BOTH


static func _replace(action: StringName, event: InputEvent) -> void:
	_clear(action)
	InputMap.action_add_event(action, event)


static func _clear(action: StringName) -> void:
	for event in InputMap.action_get_events(action):
		if encode(event) != "":
			InputMap.action_erase_event(action, event)
