class_name HudStatus
extends VBoxContainer
## Top right corner: hour, weather, money, wanted stars, the thing in hand.

const STAR: float = 34.0
const MONEY_SECONDS: float = 3.5

var _clock: Label
var _sky: TextureRect
var _money: Label
var _change: Label
var _stars: Control
var _hand: HBoxContainer
var _hand_icon: TextureRect
var _hand_name: Label
var _ammo: Label
var _shown_money: float = -1.0
var _change_left: float = 0.0
var _time: float = 0.0
var _item: StringName = &"-"


func _init() -> void:
	add_theme_constant_override("separation", 4)
	alignment = BoxContainer.ALIGNMENT_BEGIN
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _ready() -> void:
	_clock = _shaded(UiKit.label("", &"Heading"))
	_sky = UiKit.icon(&"sun", 30.0, UiPalette.SAND)
	add_child(_right([_sky, _clock]))
	_money = _shaded(UiKit.label("", &"Number"))
	add_child(_right([_money]))
	_change = _shaded(UiKit.label("", &"Subheading"))
	add_child(_right([_change]))
	_stars = Control.new()
	_stars.custom_minimum_size = Vector2(STAR * 5.0, STAR)
	_stars.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stars.draw.connect(_draw_stars)
	add_child(_right([_stars]))
	_hand_icon = UiKit.icon(&"equipment", 64.0)
	_hand_name = _shaded(UiKit.label("", &"Subheading"))
	_ammo = _shaded(UiKit.label("", &"Heading"))
	var texts := UiKit.vbox(-4, [_hand_name, _ammo])
	texts.alignment = BoxContainer.ALIGNMENT_CENTER
	for label: Label in [_hand_name, _ammo]:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_hand = _right([texts, _hand_icon])
	add_child(_hand)
	Events.transaction.connect(_on_transaction)


func _right(children: Array[Control]) -> HBoxContainer:
	var row := UiKit.hbox(12, children)
	row.alignment = BoxContainer.ALIGNMENT_END
	return row


func _shaded(label: Label) -> Label:
	label.add_theme_color_override("font_shadow_color", Color(UiPalette.DEEP, 0.85))
	label.add_theme_constant_override("shadow_offset_x", 2)
	label.add_theme_constant_override("shadow_offset_y", 2)
	return label


func _process(delta: float) -> void:
	if not is_visible_in_tree() or Game.player == null:
		return
	_time += delta
	_clock.text = Clock.time_text()
	_sky.texture = UiIcons.for_weather(Weather.current, Clock.is_night())
	var total := float(Economy.cash)
	if _shown_money < 0.0:
		_shown_money = total
	_shown_money = move_toward(
		_shown_money, total, maxf(absf(total - _shown_money), 40.0) * delta * 5.0
	)
	_money.text = UiFormat.money(roundi(_shown_money))
	_change_left -= delta
	_change.modulate.a = clampf(_change_left, 0.0, 1.0)
	_stars.visible = Police.level > 0
	_stars.queue_redraw()
	_show_hand()


func _show_hand() -> void:
	var hands := Game.player.equipment
	if hands.current != _item:
		_item = hands.current
		var item := ItemDb.get_item(_item)
		_hand.visible = item != null
		if item != null:
			_hand_name.text = item.name
			_hand_icon.texture = UiIcons.for_item(item)
	if hands.clip >= 0:
		_ammo.text = "%d / %d" % [hands.clip, hands.reserve]
		if hands.is_reloading():
			_ammo.text = "Recarregando"
	else:
		_ammo.text = ""


func _draw_stars() -> void:
	var is_hidden := Police.state == &"search"
	for i in Police.MAX_LEVEL:
		var box := Rect2(i * STAR, 0.0, STAR - 4.0, STAR - 4.0)
		var is_lit := i >= Police.MAX_LEVEL - Police.level
		var tint := UiPalette.BUOY if is_lit else Color(UiPalette.STEEL_300, 0.5)
		if is_lit and is_hidden:
			tint.a = 0.35 + 0.45 * absf(sin(_time * 3.0))
		var icon: StringName = &"star_full" if is_lit else &"star_empty"
		_stars.draw_texture_rect(UiIcons.texture(icon), box, false, tint)


func _on_transaction(amount: int, reason: String) -> void:
	if amount == 0:
		return
	_change.text = "%s  %s" % [reason, UiFormat.signed_money(amount)]
	_change.add_theme_color_override(
		"font_color", UiPalette.TEAL_BRIGHT if amount > 0 else UiPalette.RUST_BRIGHT
	)
	_change_left = MONEY_SECONDS
