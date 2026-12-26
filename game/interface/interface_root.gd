class_name InterfaceRoot
extends CanvasLayer
## STUB (owner: Interface). Menus, HUD, shops, maps. Main listens to the
## three request signals; everything else goes through Events.

signal new_game_requested
signal continue_requested
signal quit_to_menu_requested

var _label: Label


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_label = Label.new()
	_label.position = Vector2(24, 24)
	add_child(_label)
	show_main_menu()


func show_main_menu() -> void:
	_label.text = "Enter: novo jogo"


## progress 0..1 while the world streams in.
func show_loading(progress: float, _hint: String = "") -> void:
	_label.text = "Carregando %d%%" % roundi(progress * 100.0)


func show_game() -> void:
	_label.text = ""


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_accept") and Game.state == Game.State.MENU:
		new_game_requested.emit()
