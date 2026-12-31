class_name OptionsScreen
extends UiScreen
## Settings in tabs. Every row changes the value at once; left and right
## step through it, clicking moves forward.

const ON_OFF: Array = [["Desligado", false], ["Ligado", true]]
const VOLUME: Array = [0.0, 1.0, 0.1]
const TABS: Array = [
	[
		"Jogo",
		[
			["Legendas", &"subtitles", ON_OFF],
			["Tamanho da legenda", &"subtitle_size", [0.8, 1.6, 0.1]],
			["Marcar o alvo na tela", &"crosshair", ON_OFF],
			["Mapa gira com a câmera", &"minimap_rotates", ON_OFF],
			["Alcance do mapa pequeno", &"minimap_range", [0.5, 2.0, 0.25]],
			["Marcas para daltônicos", &"colorblind_markers", ON_OFF],
			["Tremor da câmera", &"camera_shake", VOLUME],
			["Clarões e bordas vermelhas", &"flash_effects", ON_OFF],
			["Menos movimento nos menus", &"reduce_motion", ON_OFF],
			["Tamanho da interface", &"ui_scale", [0.8, 1.3, 0.05]],
		]
	],
	[
		"Imagem",
		[
			["Janela", &"window_mode", [["Janela", &"windowed"], ["Tela cheia", &"fullscreen"]]],
			["Qualidade", &"quality", [["Baixa", 0], ["Média", 1], ["Alta", 2], ["Ultra", 3]]],
			["Escala de renderização", &"render_scale", [0.5, 1.0, 0.05]],
			["Campo de visão", &"fov", [60.0, 100.0, 5.0]],
			["Distância de visão", &"view_distance", [0.5, 1.5, 0.1]],
			["Pessoas na rua", &"population_density", [0.0, 1.5, 0.25]],
			["Trânsito", &"traffic_density", [0.0, 1.5, 0.25]],
			["Sincronia vertical", &"vsync", ON_OFF],
			[
				"Limite de quadros",
				&"fps_limit",
				[["Sem limite", 0], ["30", 30], ["60", 60], ["120", 120]]
			],
			["Mostrar quadros por segundo", &"show_fps", ON_OFF],
		]
	],
	[
		"Som",
		[
			["Geral", &"volume_master", VOLUME],
			["Música", &"volume_music", VOLUME],
			["Efeitos", &"volume_sfx", VOLUME],
			["Ambiente", &"volume_ambience", VOLUME],
			["Silenciar fora da janela", &"mute_unfocused", ON_OFF],
		]
	],
	[
		"Controles",
		[
			["Sensibilidade do mouse", &"mouse_sensitivity", [0.2, 3.0, 0.1]],
			["Sensibilidade do analógico", &"stick_sensitivity", [0.2, 3.0, 0.1]],
			["Inverter vertical", &"invert_y", ON_OFF],
			["Inverter horizontal", &"invert_x", ON_OFF],
			["Agachar alterna", &"toggle_crouch", ON_OFF],
			["Mirar alterna", &"toggle_aim", ON_OFF],
			["Correr alterna", &"toggle_sprint", ON_OFF],
			["Vibração", &"vibration", ON_OFF],
		]
	],
]

var _tab: int = 0
var _tabs: HBoxContainer
var _rows: VBoxContainer
## The key row that waits for the next key, or null.
var _waiting: Button = null


func build() -> void:
	var body := make_page("Opções", "Regulagens")
	_tabs = UiKit.hbox(4)
	for i in TABS.size():
		var button := UiKit.button(TABS[i][0], _show_tab.bind(i), &"TabButton")
		button.toggle_mode = true
		button.focus_mode = Control.FOCUS_NONE
		_tabs.add_child(button)
	body.add_child(_tabs)
	body.add_child(UiKit.spacer(0.0, 12.0))
	_rows = UiKit.vbox(6)
	body.add_child(UiKit.scroll(_rows))
	_show_tab(int(params.get("tab", 0)))


func hints() -> Array:
	return [
		[[&"ui_left", &"ui_right"], "Mudar"],
		[[&"ui_tab_prev", &"ui_tab_next"], "Aba"],
		[&"ui_cancel", "Voltar"],
	]


func handle(event: InputEvent) -> bool:
	if _waiting != null:
		return _take_key(event)
	if event.is_action_pressed(&"ui_tab_next") or event.is_action_pressed(&"ui_tab_prev"):
		var step := 1 if event.is_action_pressed(&"ui_tab_next") else -1
		_show_tab(wrapi(_tab + step, 0, TABS.size()))
		restore_focus()
		return true
	for action: StringName in [&"ui_left", &"ui_right"]:
		if event.is_action_pressed(action, true):
			var row := get_viewport().gui_get_focus_owner()
			if row != null and row.has_meta(&"row"):
				_step(row, 1 if action == &"ui_right" else -1, false)
				return true
	return false


func first_focus() -> Control:
	return UiKit.first_focusable(_rows)


func _show_tab(index: int) -> void:
	_waiting = null
	_tab = index
	for i in _tabs.get_child_count():
		(_tabs.get_child(i) as Button).set_pressed_no_signal(i == index)
	UiKit.clear(_rows)
	for row: Array in TABS[index][1]:
		_rows.add_child(_make_row(row))
	if TABS[index][0] == "Controles":
		_add_key_list()


func _make_row(row: Array) -> Button:
	var button := UiKit.button("", Callable(), &"RowButton")
	button.custom_minimum_size.y = 52.0
	button.set_meta(&"row", row)
	button.pressed.connect(func() -> void: _step(button, 1, true))
	var value := UiKit.label("", &"BodyStrong")
	value.name = "Value"
	var line := UiKit.hbox(12, [UiKit.clipped(row[0], &"BodyStrong"), value])
	button.add_child(UiKit.full_rect(UiKit.padded(line, 24, 6)))
	_show_value(button)
	return button


func _show_value(button: Button) -> void:
	var row: Array = button.get_meta(&"row")
	var value: Variant = UiPrefs.read(row[1])
	var text := ""
	if row[2][0] is Array:
		for choice: Array in row[2]:
			if choice[1] == value:
				text = choice[0]
	elif float(row[2][1]) > 10.0:
		text = str(roundi(value))
	else:
		text = UiFormat.percent(float(value))
	(button.find_child("Value", true, false) as Label).text = text


func _step(button: Control, way: int, wraps: bool) -> void:
	var row: Array = button.get_meta(&"row")
	var value: Variant = UiPrefs.read(row[1])
	var next: Variant = value
	if row[2][0] is Array:
		var choices: Array = row[2]
		var at := 0
		for i in choices.size():
			if choices[i][1] == value:
				at = i
		at = wrapi(at + way, 0, choices.size())
		next = choices[at][1]
	else:
		var low: float = row[2][0]
		var high: float = row[2][1]
		next = snappedf(float(value) + way * float(row[2][2]), 0.01)
		if wraps and next > high + 0.001:
			next = low
		next = clampf(next, low, high)
	Settings.set_value(row[1], next)
	if row[1] == &"window_mode":
		Settings.set_value(&"fullscreen", next == &"fullscreen")
	UiSound.move()
	_show_value(button)


func _add_key_list() -> void:
	_rows.add_child(UiKit.spacer(0.0, 10.0))
	_rows.add_child(UiKit.label("Teclas e botões do mouse", &"Subheading"))
	_rows.add_child(UiKit.label("Escolha uma linha e aperte a tecla nova. Esc desiste.", &"Small"))
	for row: Array in KeyBindings.ACTIONS:
		_rows.add_child(_make_key_row(row))
	_rows.add_child(UiKit.button("Voltar às teclas originais", _reset_keys))


func _make_key_row(row: Array) -> Button:
	var button := UiKit.button("", Callable(), &"RowButton")
	button.custom_minimum_size.y = 48.0
	button.set_meta(&"action", row[0])
	button.pressed.connect(_wait_for_key.bind(button))
	var glyph := KeyGlyph.create(row[0], 30.0)
	glyph.name = "Key"
	glyph.fixed_event = KeyBindings.current(row[0])
	var note := UiKit.label("", &"BodyStrong")
	note.name = "Note"
	var line := UiKit.hbox(12, [UiKit.clipped(row[1], &"BodyStrong"), note, glyph])
	button.add_child(UiKit.full_rect(UiKit.padded(line, 24, 6)))
	return button


func _wait_for_key(button: Button) -> void:
	_waiting = button
	(button.find_child("Note", true, false) as Label).text = "Aperte a tecla nova"
	(button.find_child("Key", true, false) as Control).hide()


## Uses up every event until a key or mouse button arrives.
func _take_key(event: InputEvent) -> bool:
	if not event.is_pressed() or event.is_echo():
		return not event is InputEventMouseMotion
	if KeyBindings.encode(event) == "" and not event.is_action(&"ui_cancel"):
		return true
	var action: StringName = _waiting.get_meta(&"action")
	_waiting = null
	if not event.is_action(&"ui_cancel"):
		KeyBindings.assign(action, event)
	for button: Node in _rows.get_children():
		if not button.has_meta(&"action"):
			continue
		(button.find_child("Note", true, false) as Label).text = ""
		var glyph: KeyGlyph = button.find_child("Key", true, false)
		glyph.fixed_event = KeyBindings.current(button.get_meta(&"action"))
		glyph.show()
	UiSound.move()
	return true


func _reset_keys() -> void:
	KeyBindings.reset()
	_show_tab(_tab)
	restore_focus()
