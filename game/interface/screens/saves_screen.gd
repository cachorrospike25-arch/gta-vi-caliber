class_name SavesScreen
extends UiScreen
## Save files. params.mode: &"save" or &"load".

var _list: VBoxContainer


func build() -> void:
	var is_saving: bool = params.get("mode", &"load") == &"save"
	var body := make_page("Salvar" if is_saving else "Carregar", "Diário de bordo")
	_list = UiKit.vbox(8)
	body.add_child(UiKit.scroll(_list))
	_fill()


func _fill() -> void:
	UiKit.clear(_list)
	var is_saving: bool = params.get("mode", &"load") == &"save"
	var slots := SaveSlots.manual() if is_saving else SaveSlots.all()
	for slot in slots:
		var info := SaveSlots.summary(slot)
		var text := SaveSlots.title(slot) + "      "
		if info.is_empty():
			text += "vazio"
		else:
			text += (
				"%s      %s, %s      %s      %s"
				% [
					info["region"],
					UiFormat.day_text(info["day"]).to_lower(),
					UiFormat.clock(info["minutes"]),
					UiFormat.money(info["money"]),
					SaveSlots.real_date(info["saved_at"]),
				]
			)
		var button := UiKit.button(text, _pick.bind(slot, info), &"RowButton", &"save")
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.disabled = info.is_empty() and not is_saving
		_list.add_child(button)


func _pick(slot: String, info: Dictionary) -> void:
	if params.get("mode", &"load") == &"load":
		ConfirmScreen.ask(
			stack,
			"Carregar este registro?",
			"O que não foi salvo no jogo atual se perde.",
			"Carregar",
			func() -> void: InterfaceRoot.current().load_slot(slot)
		)
		return
	var refusal := SaveSlots.refusal()
	if refusal != "":
		UiSound.error()
		Events.notify.emit(refusal, &"warning")
		ConfirmScreen.ask(stack, "Não dá para salvar agora", refusal, "Entendi", Callable())
	elif info.is_empty():
		_save(slot)
	else:
		ConfirmScreen.ask(
			stack, "Substituir?", "O registro antigo se perde.", "Substituir", _save.bind(slot)
		)


func _save(slot: String) -> void:
	SaveSystem.save(slot)
	_fill()
	restore_focus()
