class_name InventoryScreen
extends UiScreen
## What Ravi carries, by kind: use, equip, drop, bind to a quick slot.

const KINDS: Array = [
	["Equipamento", &"equipment"],
	["Consumo", &"consumable"],
	["Ferramentas", &"tool"],
	["Munição", &"ammo"],
	["Achados", &"collectible"],
	["Missão", &"mission"],
]

var _kind: int = 0
var _tabs: HBoxContainer
var _grid: GridContainer
var _name: Label
var _text: Label
var _facts: VBoxContainer
var _load: Label
var _shown: ItemDef


func _init() -> void:
	toggle_action = &"inventory"


func build() -> void:
	_load = UiKit.label("", &"Heading")
	var body := make_page("Inventário", "Mochila", _load)
	_tabs = UiKit.hbox(4)
	for i in KINDS.size():
		var button := UiKit.button(KINDS[i][0], _show_kind.bind(i), &"TabButton")
		button.toggle_mode = true
		button.focus_mode = Control.FOCUS_NONE
		_tabs.add_child(button)
	body.add_child(_tabs)
	body.add_child(UiKit.spacer(0.0, 12.0))
	_grid = UiKit.grid(6, 12)
	_name = UiKit.label("", &"Heading")
	_text = UiKit.text("", &"Body", 420.0)
	_facts = UiKit.vbox(8)
	var card := UiKit.panel(&"Card", UiKit.vbox(10, [_name, _text, UiKit.rule(), _facts]))
	card.custom_minimum_size.x = 480.0
	var row := UiKit.hbox(30, [UiKit.scroll(_grid), card])
	body.add_child(UiKit.expand(row))
	var first := 0
	while first < KINDS.size() - 1 and Inventory.of_category(KINDS[first][1]).is_empty():
		first += 1
	_show_kind(first)


func first_focus() -> Control:
	return UiKit.first_focusable(_grid)


func hints() -> Array:
	return [
		[&"ui_accept", "Usar ou equipar"],
		[&"ui_option_a", "Atalho"],
		[&"ui_option_b", "Largar"],
		[[&"ui_tab_prev", &"ui_tab_next"], "Tipo"],
		[&"ui_cancel", "Voltar"],
	]


func handle(event: InputEvent) -> bool:
	if event.is_action_pressed(&"ui_tab_next") or event.is_action_pressed(&"ui_tab_prev"):
		var step := 1 if event.is_action_pressed(&"ui_tab_next") else -1
		_show_kind(wrapi(_kind + step, 0, KINDS.size()))
		restore_focus()
		return true
	if _shown == null:
		return false
	if event.is_action_pressed(&"ui_option_b"):
		if _shown.is_droppable():
			Inventory.drop(_shown.id, 1)
			_show_kind(_kind)
		else:
			UiSound.error()
		return true
	if event.is_action_pressed(&"ui_option_a"):
		_bind_slot()
		return true
	return false


## Next free quick slot, or off when it already has one.
func _bind_slot() -> void:
	var at := Inventory.quick_slots.find(_shown.id)
	if at >= 0:
		Inventory.assign_slot(at, &"")
	else:
		var free := Inventory.quick_slots.find(&"")
		Inventory.assign_slot(free if free >= 0 else Inventory.quick_slots.size() - 1, _shown.id)
	UiSound.accept()
	_describe(_shown)


func _show_kind(index: int) -> void:
	_kind = index
	_shown = null
	for i in _tabs.get_child_count():
		(_tabs.get_child(i) as Button).set_pressed_no_signal(i == index)
	UiKit.clear(_grid)
	_load.text = (
		"%s de %s kg"
		% [UiFormat.decimal(Inventory.weight()), UiFormat.decimal(Inventory.capacity())]
	)
	var items := Inventory.of_category(KINDS[index][1])
	for item in items:
		_grid.add_child(_tile(item))
	if items.is_empty():
		_grid.add_child(UiKit.label("Nada deste tipo.", &"Small"))
		_name.text = ""
		_text.text = ""
		UiKit.clear(_facts)
	else:
		_describe(items[0])


func _tile(item: ItemDef) -> Button:
	var tile := UiKit.button("", _use.bind(item), &"RowButton")
	tile.custom_minimum_size = Vector2(150, 150)
	tile.focus_entered.connect(_describe.bind(item))
	var picture := UiKit.picture(UiIcons.for_item(item), 104.0)
	picture.size_flags_vertical = Control.SIZE_EXPAND_FILL
	tile.add_child(UiKit.full_rect(UiKit.padded(picture, 14, 14)))
	var amount := Inventory.count(item.id)
	if amount > 1:
		var count := UiKit.label(str(amount), &"BodyStrong")
		tile.add_child(count)
		count.set_anchors_and_offsets_preset(
			Control.PRESET_BOTTOM_RIGHT, Control.PRESET_MODE_MINSIZE, 10
		)
	if Inventory.equipped == item.id:
		var mark := UiKit.icon(&"check", 26.0, UiPalette.TEAL_BRIGHT)
		mark.position = Vector2(10, 8)
		tile.add_child(mark)
	return tile


func _describe(item: ItemDef) -> void:
	_shown = item
	_name.text = item.name
	_text.text = item.description
	UiKit.clear(_facts)
	_facts.add_child(UiKit.fact("Quantidade", str(Inventory.count(item.id))))
	if item.weight > 0.0:
		_facts.add_child(UiKit.fact("Peso", UiFormat.decimal(item.weight, 2) + " kg"))
	if item.price > 0:
		_facts.add_child(UiKit.fact("Valor", UiFormat.money(item.price)))
	for fact: Array in [["damage", "Dano"], ["heal", "Cura"], ["armor", "Proteção"]]:
		if item.data.has(fact[0]):
			_facts.add_child(UiKit.fact(fact[1], str(roundi(float(item.data[fact[0]])))))
	var slot := Inventory.quick_slots.find(item.id)
	_facts.add_child(UiKit.fact("Atalho", str(slot + 1) if slot >= 0 else "nenhum"))


func _use(item: ItemDef) -> void:
	if item.category == &"equipment":
		Inventory.equip(&"" if Inventory.equipped == item.id else item.id)
	elif not Inventory.use(item.id):
		UiSound.error()
		return
	var at := get_viewport().gui_get_focus_owner().get_index()
	_show_kind(_kind)
	var left := _grid.get_child_count()
	var next := _grid.get_child(mini(at, left - 1)) as Button
	if next != null:
		next.grab_focus()
