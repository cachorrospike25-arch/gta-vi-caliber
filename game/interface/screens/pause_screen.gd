class_name PauseScreen
extends UiScreen
## The game stopped: resume, map, inventory, missions, save, options, leave.


func build() -> void:
	var body := make_page("Pausa", _where())
	var list := UiKit.vbox(4)
	_entry(list, "Continuar", func() -> void: stack.close_all())
	_entry(list, "Mapa", func() -> void: stack.open(&"map"))
	_entry(list, "Inventário", func() -> void: stack.open(&"inventory"))
	_entry(list, "Missões", func() -> void: stack.open(&"missions"))
	_entry(list, "Salvar", func() -> void: stack.open(&"saves", {"mode": &"save"}))
	_entry(list, "Carregar", func() -> void: stack.open(&"saves", {"mode": &"load"}))
	_entry(list, "Opções", func() -> void: stack.open(&"options"))
	_entry(list, "Menu principal", _leave)
	var controls: Array[Control] = []
	controls.assign(list.get_children())
	UiKit.wrap_focus(controls)
	list.custom_minimum_size.x = 460.0
	var facts := UiKit.vbox(10)
	facts.custom_minimum_size.x = 620.0
	for line: Array in _statistics():
		facts.add_child(UiKit.fact(line[0], line[1]))
	var card := UiKit.panel(&"Card", facts)
	card.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	body.add_child(UiKit.hbox(60, [list, UiKit.spacer(), card]))


func hints() -> Array:
	return [[&"ui_accept", "Selecionar"], [&"ui_cancel", "Voltar ao jogo"]]


func _entry(list: VBoxContainer, text: String, action: Callable) -> void:
	var button := UiKit.button(text, action, &"MenuButton2")
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	list.add_child(button)


func _where() -> String:
	var at := Game.player.global_position
	var region: String = MapLayout.region_at(at.x, at.z)["name"]
	return "%s, %s, %s" % [region, UiFormat.day_text(Clock.day).to_lower(), Clock.time_text()]


func _statistics() -> Array:
	var stats := Game.stats
	return [
		["Dinheiro vivo", UiFormat.money(Economy.cash)],
		["No banco", UiFormat.money(Economy.bank)],
		["Missões concluídas", str(Missions.completed.size())],
		["Distância a pé", UiFormat.distance(float(stats.get(&"distance_walked", 0.0)))],
		["Veículos tomados", str(int(stats.get(&"vehicles_taken", 0.0)))],
		["Lugares secretos", str(int(stats.get(&"secrets_found", 0.0)))],
		["Vezes no hospital", str(int(stats.get(&"times_downed", 0.0)))],
		["Vezes detido", str(int(stats.get(&"arrests", 0.0)))],
		["Tempo de jogo", UiFormat.duration(float(stats.get(&"play_seconds", 0.0)))],
	]


func _leave() -> void:
	ConfirmScreen.ask(
		stack,
		"Voltar ao menu?",
		"O jogo é salvo antes de sair.",
		"Salvar e sair",
		func() -> void: InterfaceRoot.current().quit_to_menu_requested.emit()
	)
