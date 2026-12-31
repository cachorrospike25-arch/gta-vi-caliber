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
const KEYS: Array = [
	[&"move_forward", "Andar para a frente"],
	[&"sprint", "Correr"],
	[&"jump", "Pular, escalar"],
	[&"crouch", "Agachar"],
	[&"interact", "Interagir"],
	[&"enter_vehicle", "Entrar e sair de veículo"],
	[&"aim", "Mirar"],
	[&"fire", "Usar o que está na mão"],
	[&"reload", "Recarregar"],
	[&"melee", "Golpe"],
	[&"handbrake", "Freio de mão"],
	[&"horn", "Buzina"],
	[&"headlights", "Faróis"],
	[&"camera_mode", "Trocar a câmera"],
	[&"map", "Mapa"],
	[&"inventory", "Inventário"],
	[&"phone", "Diário de missões"],
]

var _tab: int = 0
var _tabs: HBoxContainer
var _rows: VBoxContainer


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
	_rows.add_child(UiKit.label("Teclas", &"Subheading"))
	var table := UiKit.grid(3, 14)
	for key: Array in KEYS:
		var glyph := KeyGlyph.create(key[0], 30.0)
		var line := UiKit.hbox(12, [glyph, UiKit.label(key[1], &"Small")])
		line.custom_minimum_size.x = 440.0
		table.add_child(line)
	_rows.add_child(table)
