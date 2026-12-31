class_name ShopScreen
extends UiScreen
## One page for every counter: params.shop is a place id or a counter name
## that Shops understands. The economy decides what is on offer.

var _shop: StringName
var _tab: String = ""
var _tabs: HBoxContainer
var _list: VBoxContainer
var _name: Label
var _text: Label
var _picture: TextureRect
var _price: Label
var _money: Label
var _offers: Array[Dictionary] = []


func build() -> void:
	_shop = params.get("shop", &"")
	_money = UiKit.label("", &"Number")
	var body := make_page(Shops.title(_shop), Shops.greeting(_shop), _money)
	_tabs = UiKit.hbox(4)
	body.add_child(_tabs)
	body.add_child(UiKit.spacer(0.0, 10.0))
	_list = UiKit.vbox(6)
	_picture = UiKit.picture(null, 210.0)
	_name = UiKit.text("", &"Heading", 400.0)
	_text = UiKit.text("", &"Body", 400.0)
	_price = UiKit.label("", &"Number")
	var details := UiKit.vbox(12, [_picture, _name, _text, UiKit.spacer(), _price])
	var card := UiKit.panel(&"Card", details)
	card.custom_minimum_size.x = 470.0
	body.add_child(UiKit.expand(UiKit.hbox(30, [UiKit.scroll(_list), card])))
	_reload()


func first_focus() -> Control:
	return UiKit.first_focusable(_list)


func hints() -> Array:
	return [
		[&"ui_accept", "Escolher"],
		[[&"ui_tab_prev", &"ui_tab_next"], "Seção"],
		[&"ui_cancel", "Sair"],
	]


func handle(event: InputEvent) -> bool:
	if not (event.is_action_pressed(&"ui_tab_next") or event.is_action_pressed(&"ui_tab_prev")):
		return false
	var names := _tab_names()
	var step := 1 if event.is_action_pressed(&"ui_tab_next") else -1
	if names.size() > 1:
		_show_tab(names[wrapi(names.find(_tab) + step, 0, names.size())])
		restore_focus()
	return true


func _tab_names() -> PackedStringArray:
	var names := PackedStringArray()
	for offer in _offers:
		if offer["tab"] not in names:
			names.append(offer["tab"])
	return names


func _reload() -> void:
	_offers = Shops.offers(_shop)
	_money.text = UiFormat.money(Economy.balance())
	var names := _tab_names()
	UiKit.clear(_tabs)
	for tab in names:
		var button := UiKit.button(tab, _show_tab.bind(tab), &"TabButton")
		button.toggle_mode = true
		button.focus_mode = Control.FOCUS_NONE
		_tabs.add_child(button)
	_show_tab(_tab if _tab in names else (names[0] if not names.is_empty() else ""))


func _show_tab(tab: String) -> void:
	_tab = tab
	for button: Button in _tabs.get_children():
		button.set_pressed_no_signal(button.text == tab)
	UiKit.clear(_list)
	for offer in _offers:
		if offer["tab"] == tab:
			_list.add_child(_row(offer))
	if _offers.is_empty():
		_list.add_child(UiKit.label(Shops.empty_text(_shop), &"Body"))
		_name.text = ""
		_text.text = ""
		_price.text = ""
	elif _list.get_child_count() > 0:
		_describe((_list.get_child(0) as Button).get_meta(&"offer"))


func _row(offer: Dictionary) -> Button:
	var row := UiKit.button("", _choose.bind(offer), &"RowButton")
	row.custom_minimum_size.y = 58.0
	row.set_meta(&"offer", offer)
	row.focus_entered.connect(_describe.bind(offer))
	var is_dear: bool = int(offer["price"]) > 0 and not Economy.can_afford(offer["price"])
	var price := UiKit.label(_price_text(offer), &"BodyStrong")
	if is_dear:
		price.add_theme_color_override("font_color", UiPalette.RUST_BRIGHT)
	var line: Array[Control] = []
	if offer.has("color"):
		var swatch := ColorRect.new()
		swatch.color = offer["color"]
		swatch.custom_minimum_size = Vector2(34, 34)
		swatch.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		swatch.mouse_filter = Control.MOUSE_FILTER_IGNORE
		line.append(swatch)
	elif offer.get("icon") is Texture2D:
		line.append(UiKit.picture(offer["icon"], 40.0))
	line.append(UiKit.clipped(offer["title"], &"BodyStrong"))
	line.append(price)
	row.add_child(UiKit.full_rect(UiKit.padded(UiKit.hbox(16, line), 20, 6)))
	return row


func _price_text(offer: Dictionary) -> String:
	if offer.get("state", "") != "":
		return offer["state"]
	var price: int = offer["price"]
	return (
		UiFormat.money(price)
		if price > 0
		else ("Grátis" if price == 0 else "+ " + UiFormat.money(-price))
	)


func _describe(offer: Dictionary) -> void:
	_name.text = offer["title"]
	_text.text = offer.get("detail", "")
	_price.text = _price_text(offer)
	_picture.texture = offer["icon"] if offer.get("icon") is Texture2D else null
	_picture.visible = _picture.texture != null


func _choose(offer: Dictionary) -> void:
	var at := get_viewport().gui_get_focus_owner().get_index()
	var refusal := Shops.buy(offer)
	if refusal != "":
		UiSound.error()
		_text.text = refusal
		return
	Sound.play(&"ui_purchase")
	if offer.get("closes", false):
		stack.close_all()
		return
	_reload()
	var next := _list.get_child(clampi(at, 0, maxi(_list.get_child_count() - 1, 0))) as Button
	if next != null:
		next.grab_focus()
