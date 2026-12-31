class_name MissionsScreen
extends UiScreen
## Journal: the mission under way, those waiting for Ravi, those done, the
## messages of the phone and the town's newspaper.

var _list: VBoxContainer


func _init() -> void:
	toggle_action = &"phone"


func build() -> void:
	var body := make_page("Diário", "Missões, recados e jornal")
	_list = UiKit.vbox(8)
	body.add_child(UiKit.scroll(_list))
	_fill()


func hints() -> Array:
	return [[&"ui_accept", "Marcar no mapa"], [&"ui_cancel", "Voltar"]]


func _fill() -> void:
	UiKit.clear(_list)
	if Missions.run != null:
		var mission := MissionDb.get_mission(Missions.active)
		_heading("Agora")
		_row(mission["title"], Missions.objective_text(), Callable(), &"mission")
		_row("Abandonar a missão", "Dá para começar de novo depois.", _abandon, &"exit")
	var open := Missions.available()
	if not open.is_empty():
		_heading("À espera de Ravi")
	for mission in open:
		var detail := "%s, %s. %s" % [mission["giver_name"], mission["region"], mission["summary"]]
		if not mission["open_now"]:
			detail += " Só das %02dh às %02dh." % [mission["hours"][0], mission["hours"][1]]
		_row(mission["title"], detail, _go_to.bind(mission["position"]), &"target")
	var done := Missions.log_entries().filter(
		func(entry: Dictionary) -> bool: return entry["state"] == &"completed"
	)
	if not done.is_empty():
		_heading("Concluídas")
	for entry: Dictionary in done:
		_row(entry["title"], entry["summary"], Callable(), &"check")
	var pages := Missions.headlines()
	if not pages.is_empty():
		_heading("O Farol de Ilhavera")
	for page in pages.slice(0, 6):
		_row(page["title"], page["body"], Callable(), &"newspaper")
	if _list.get_child_count() == 0:
		_list.add_child(UiKit.label("Nada anotado ainda.", &"Body"))


func _heading(text: String) -> void:
	_list.add_child(UiKit.label(text, &"Subheading"))


func _row(title: String, detail: String, action: Callable, icon: StringName) -> void:
	var words := UiKit.vbox(0, [UiKit.label(title, &"BodyStrong"), UiKit.text(detail, &"Small")])
	UiKit.expand(words, true, false)
	var line := UiKit.hbox(18, [UiKit.icon(icon, 34.0, UiPalette.SAND), words])
	var button := UiKit.button("", action, &"RowButton")
	var lines := ceili(detail.length() / 130.0)
	button.custom_minimum_size.y = 52.0 + 26.0 * maxi(lines, 1)
	button.add_child(UiKit.full_rect(UiKit.padded(line, 22, 10)))
	_list.add_child(button)


func _go_to(position: Vector3) -> void:
	InterfaceRoot.current().set_waypoint(position)
	Events.notify.emit("Destino marcado no mapa.", &"info")
	stack.close_all()


func _abandon() -> void:
	ConfirmScreen.ask(
		stack,
		"Abandonar a missão?",
		"O progresso desta missão se perde.",
		"Abandonar",
		func() -> void:
			Missions.abandon()
			stack.close_all(),
		true
	)
