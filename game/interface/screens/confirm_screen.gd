class_name ConfirmScreen
extends UiScreen
## Question over the current page. params: title, text, and options: Array of
## {"text", "style", "action": Callable}. Backing out answers nothing.


func _init() -> void:
	is_dialog = true
	backdrop = &"blur"


## The usual yes or no question. `action` runs after the dialog closed.
static func ask(
	on: ScreenStack, title: String, text: String, yes: String, action: Callable, danger := false
) -> void:
	var style := &"DangerButton" if danger else &"PrimaryButton"
	var options := [
		{"text": yes, "style": style, "action": action},
		{"text": "Cancelar", "style": &"Button", "action": Callable()},
	]
	on.open(&"confirm", {"title": title, "text": text, "options": options, "focus": 1})


func build() -> void:
	var shade := ColorRect.new()
	shade.color = Color(UiPalette.DEEP, 0.55)
	add_child(UiKit.full_rect(shade))
	var buttons := UiKit.hbox(16)
	for option: Dictionary in params.get("options", []):
		var button := UiKit.button(
			option["text"], _answer.bind(option.get("action", Callable())), option.get("style", &"")
		)
		button.custom_minimum_size.x = 190.0
		buttons.add_child(button)
	buttons.alignment = BoxContainer.ALIGNMENT_END
	var focusable: Array[Control] = []
	focusable.assign(buttons.get_children())
	UiKit.wrap_focus(focusable, true)
	var body := UiKit.vbox(18)
	body.add_child(UiKit.label(params.get("title", ""), &"Heading"))
	body.add_child(UiKit.text(params.get("text", ""), &"Body", 640.0))
	body.add_child(UiKit.spacer(0.0, 8.0))
	body.add_child(buttons)
	var center := CenterContainer.new()
	center.add_child(UiKit.panel(&"Sheet", body))
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(UiKit.full_rect(center))


## Dangerous questions start on the harmless answer.
func first_focus() -> Control:
	var buttons := find_children("*", "Button", true, false)
	if buttons.is_empty():
		return null
	return buttons[mini(int(params.get("focus", 0)), buttons.size() - 1)]


func _answer(action: Callable) -> void:
	close()
	if action.is_valid():
		action.call()
