class_name MainMenuScreen
extends UiScreen
## Title page over the harbour at dusk: continue, new game, load, options,
## credits, quit.

const VIEW := Vector2(2560.0, 1440.0)


func _init() -> void:
	backdrop = &"none"
	pauses_game = false


func build() -> void:
	add_child(UiKit.full_rect(_harbour()))
	add_child(UiKit.full_rect(_border()))
	var title := UiKit.label("Maré de Ferro", &"Title")
	title.add_theme_font_size_override("font_size", 104)
	var place := UiKit.label("Ilhavera, 14° 32' S", &"Chart")
	var list := UiKit.vbox(2)
	var newest := SaveSlots.newest()
	if newest != "":
		_entry(list, "Continuar", func() -> void: _load(newest))
	_entry(list, "Novo jogo", _new_game.bind(newest != ""))
	if newest != "":
		_entry(list, "Carregar", func() -> void: stack.open(&"saves", {"mode": &"load"}))
	_entry(list, "Opções", func() -> void: stack.open(&"options"))
	_entry(list, "Créditos", func() -> void: stack.open(&"credits"))
	_entry(list, "Sair", _quit)
	var controls: Array[Control] = []
	controls.assign(list.get_children())
	UiKit.wrap_focus(controls)
	var foot := HintBar.new()
	foot.show_hints([[&"ui_accept", "Selecionar"]])
	var column := UiKit.vbox(
		0,
		[UiKit.spacer(), title, place, UiKit.spacer(0.0, 34.0), list, UiKit.spacer(0.0, 40.0), foot]
	)
	column.custom_minimum_size.x = 620.0
	column.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	add_child(UiKit.full_rect(UiKit.padded(column, 120, 56)))


func _entry(list: VBoxContainer, text: String, action: Callable) -> void:
	var button := UiKit.button(text, action, &"MenuButton2")
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.custom_minimum_size.x = 430.0
	button.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	list.add_child(button)


func _harbour() -> ColorRect:
	var rect := ColorRect.new()
	var paint := ShaderMaterial.new()
	paint.shader = load("res://interface/shaders/menu_scene.gdshader")
	paint.set_shader_parameter("city", load("res://interface/art/menu_city.webp"))
	paint.set_shader_parameter("lights", load("res://interface/art/menu_lights.webp"))
	paint.set_shader_parameter("motion", 0.0 if UiPrefs.read(&"reduce_motion") else 1.0)
	paint.set_shader_parameter("view_size", VIEW)
	rect.material = paint
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return rect


func _border() -> ChartFrame:
	var frame := ChartFrame.new()
	frame.fill_alpha = 0.0
	frame.grid_alpha = 0.0
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return frame


func may_close() -> bool:
	return Game.state != Game.State.MENU


func _new_game(has_save: bool) -> void:
	if not has_save:
		InterfaceRoot.current().new_game_requested.emit()
		return
	ConfirmScreen.ask(
		stack,
		"Começar de novo?",
		"O salvamento automático será substituído. Os registros manuais continuam guardados.",
		"Novo jogo",
		func() -> void: InterfaceRoot.current().new_game_requested.emit()
	)


func _load(slot: String) -> void:
	InterfaceRoot.current().load_slot(slot)


func _quit() -> void:
	get_tree().quit()
