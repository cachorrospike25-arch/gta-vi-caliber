class_name MissionDialoguePanel
extends Control
## Self-contained dialogue box: speaker, line, choices. It only shows and
## asks; DialoguePlayer decides. Hidden automatically when another interface
## listens to Missions.dialogue_line.

signal choice_made(index: int)
signal advance_pressed
signal skip_pressed

const PANEL_WIDTH: float = 1180.0
const PANEL_HEIGHT: float = 148.0
const BOTTOM_MARGIN: float = 72.0
const CHOICE_HEIGHT: float = 52.0
const LETTERS_PER_SECOND: float = 70.0
const SKIP_HOLD_SECONDS: float = 0.7

var _name_label: Label
var _text_label: Label
var _hint_label: Label
var _choice_labels: Array[Label] = []
var _choice_count: int = 0
var _selected: int = 0
var _letters: float = 0.0
var _skip_held: float = 0.0
var _accent: Color = ChartStyle.RUST


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_name_label = ChartStyle.label(22)
	_name_label.uppercase = true
	_text_label = ChartStyle.label(30)
	_text_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_hint_label = ChartStyle.label(17, Color(ChartStyle.IVORY, 0.6))
	_hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	for node: Label in [_name_label, _text_label, _hint_label]:
		add_child(node)
	for i in 4:
		var option := ChartStyle.label(26)
		option.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		add_child(option)
		_choice_labels.append(option)
	hide()


func show_line(speaker: StringName, text: String, choices: PackedStringArray) -> void:
	_accent = ChartStyle.SEA if speaker == &"ravi" else ChartStyle.RUST
	_name_label.text = Cast.display_name(speaker)
	_text_label.text = text
	_letters = 0.0
	_text_label.visible_characters = 0
	_choice_count = mini(choices.size(), _choice_labels.size())
	_selected = 0
	for i in _choice_labels.size():
		_choice_labels[i].visible = i < _choice_count
		if i < _choice_count:
			_choice_labels[i].text = "%d   %s" % [i + 1, choices[i]]
	_hint_label.text = "" if _choice_count > 0 else _keys_hint()
	_layout()
	show()
	queue_redraw()


func _keys_hint() -> String:
	var next := InputGlyphs.event_name(KeyBindings.current(&"interact"))
	var skip := InputGlyphs.event_name(KeyBindings.current(&"jump"))
	return "%s: continuar     segurar %s: pular a cena" % [next, skip]


func panel_rect() -> Rect2:
	var width := minf(PANEL_WIDTH, size.x - 80.0)
	return Rect2((size.x - width) * 0.5, size.y - BOTTOM_MARGIN - PANEL_HEIGHT, width, PANEL_HEIGHT)


func choice_rect(index: int) -> Rect2:
	var panel := panel_rect()
	var width := panel.size.x * 0.72
	var top := panel.position.y - 58.0 - (_choice_count - index) * (CHOICE_HEIGHT + 8.0)
	return Rect2(panel.end.x - width, top, width, CHOICE_HEIGHT)


func _layout() -> void:
	var panel := panel_rect()
	_name_label.position = panel.position + Vector2(26.0, -40.0)
	_name_label.size = Vector2(500.0, 30.0)
	_text_label.position = panel.position + Vector2(34.0, 12.0)
	_text_label.size = panel.size - Vector2(68.0, 24.0)
	_hint_label.position = Vector2(panel.position.x, panel.end.y + 8.0)
	_hint_label.size = Vector2(panel.size.x, 24.0)
	for i in _choice_count:
		var rect := choice_rect(i)
		_choice_labels[i].position = rect.position + Vector2(22.0, 0.0)
		_choice_labels[i].size = rect.size - Vector2(44.0, 0.0)


func _draw() -> void:
	var panel := panel_rect()
	ChartStyle.draw_chart_frame(self, panel, Color(ChartStyle.STEEL, 0.93), _accent)
	if not _name_label.text.is_empty():
		var width := _name_label.get_minimum_size().x + 52.0
		draw_rect(Rect2(panel.position + Vector2(0.0, -46.0), Vector2(width, 42.0)), _accent)
	for i in _choice_count:
		var rect := choice_rect(i)
		var chosen := i == _selected
		draw_rect(rect, Color(_accent if chosen else ChartStyle.NIGHT, 0.95 if chosen else 0.86))
		draw_rect(rect, Color(ChartStyle.IVORY, 0.8 if chosen else 0.25), false, 1.0)


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	if _text_label.visible_characters < _text_label.text.length():
		_letters += delta * LETTERS_PER_SECOND
		_text_label.visible_characters = int(_letters)
	if Input.is_action_pressed("jump") and _choice_count == 0:
		_skip_held += delta
		if _skip_held > SKIP_HOLD_SECONDS:
			_skip_held = 0.0
			skip_pressed.emit()
	else:
		_skip_held = 0.0


func _unhandled_input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	if _choice_count == 0:
		if event.is_action_pressed("interact") or event.is_action_pressed("ui_accept"):
			_accept()
			get_viewport().set_input_as_handled()
		return
	var step := 0
	if event.is_action_pressed("move_forward") or event.is_action_pressed("ui_up"):
		step = -1
	elif event.is_action_pressed("move_back") or event.is_action_pressed("ui_down"):
		step = 1
	if step != 0:
		_selected = wrapi(_selected + step, 0, _choice_count)
		queue_redraw()
	elif event.is_action_pressed("interact") or event.is_action_pressed("ui_accept"):
		choice_made.emit(_selected)
	else:
		_pick_by_number(event)
		return
	get_viewport().set_input_as_handled()


func _accept() -> void:
	if _text_label.visible_characters < _text_label.text.length():
		_letters = _text_label.text.length()
	else:
		advance_pressed.emit()


func _pick_by_number(event: InputEvent) -> void:
	for i in _choice_count:
		if event.is_action_pressed("slot_%d" % (i + 1)):
			choice_made.emit(i)
			get_viewport().set_input_as_handled()
			return
