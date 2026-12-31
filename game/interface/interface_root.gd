class_name InterfaceRoot
extends CanvasLayer
## Everything drawn over the game: HUD below, pages above, fades on top.
## Main listens to the request signals; other modules use the methods listed
## in docs/modules/interface.md and never need this node to exist.

signal new_game_requested
signal continue_requested
signal quit_to_menu_requested
## Leave without saving (another save file is about to be loaded).
signal abandon_requested

const BLUR := """
shader_type canvas_item;
uniform sampler2D screen : hint_screen_texture, repeat_disable, filter_linear_mipmap;
uniform float amount = 0.0;
void fragment() {
	vec3 seen = textureLod(screen, SCREEN_UV, 3.4 * amount).rgb;
	COLOR = vec4(mix(seen, seen * vec3(0.30, 0.36, 0.42), amount), 1.0);
}
"""

static var _current: InterfaceRoot = null

var marks: MapMarks = MapMarks.new()
var hud: Hud
var stack: ScreenStack

var _hud_layer: CanvasLayer
var _backdrop: ColorRect
var _loading: LoadingCard
var _fade: ColorRect
var _fade_tween: Tween
var _is_cinematic: bool = false
var _answer: int = -1


## Null in tests and in scenes without an interface.
static func current() -> InterfaceRoot:
	return _current if is_instance_valid(_current) else null


func _enter_tree() -> void:
	_current = self


func _exit_tree() -> void:
	if _current == self:
		_current = null


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 10
	MenuActions.ensure()
	UiPrefs.restore()
	KeyBindings.restore()
	_hud_layer = CanvasLayer.new()
	_hud_layer.layer = 4
	add_child(_hud_layer)
	hud = Hud.new(marks)
	hud.theme = UiTheme.shared()
	_hud_layer.add_child(UiKit.full_rect(hud))
	_hud_layer.hide()
	_backdrop = ColorRect.new()
	var glass := ShaderMaterial.new()
	glass.shader = Shader.new()
	glass.shader.code = BLUR
	_backdrop.material = glass
	_backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_backdrop.hide()
	add_child(UiKit.full_rect(_backdrop))
	stack = ScreenStack.new()
	stack.theme = UiTheme.shared()
	add_child(UiKit.full_rect(stack))
	stack.changed.connect(_on_stack_changed)
	_loading = LoadingCard.new()
	_loading.theme = UiTheme.shared()
	add_child(UiKit.full_rect(_loading))
	_fade = ColorRect.new()
	_fade.color = Color(0, 0, 0, 0)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(UiKit.full_rect(_fade))
	_connect_events()
	get_window().size_changed.connect(_fit)
	_fit()
	show_main_menu()


func _connect_events() -> void:
	Settings.changed.connect(
		func(key: StringName, _value: Variant) -> void:
			if key in [&"ui_scale", &"hud_scale"]:
				_fit()
	)
	Events.player_spawned.connect(
		func(player: Node3D) -> void: hud.reticle.follow(player as Player)
	)
	Events.shop_requested.connect(func(id: StringName) -> void: open(&"shop", {"shop": id}))
	Events.garage_requested.connect(func(id: StringName) -> void: open(&"shop", {"shop": id}))
	Events.property_requested.connect(func(id: StringName) -> void: open(&"shop", {"shop": id}))
	Events.bank_requested.connect(func(id: StringName) -> void: open(&"shop", {"shop": id}))
	Events.wardrobe_requested.connect(
		func() -> void: open(&"shop", {"shop": &"wardrobe"}), CONNECT_DEFERRED
	)
	Events.poi_discovered.connect(
		func(id: StringName) -> void:
			show_banner(PoiCatalog.get_poi(id)["name"], "Lugar secreto encontrado", &"success")
	)
	Events.player_downed.connect(
		func(_cause: StringName) -> void:
			show_banner("Ravi caiu", "Os socorristas estão a caminho", &"fail")
	)
	Missions.letterbox_changed.connect(set_cinematic)
	Missions.phone_message_received.connect(
		func(message: Dictionary) -> void:
			phone_message(String(message.get("name", "")), String(message.get("text", "")))
	)


func _fit() -> void:
	UiScale.apply(get_window())


# --- flow, called by Main ----------------------------------------------------


func show_main_menu() -> void:
	_loading.hide()
	_hud_layer.hide()
	hud.messages.reset()
	marks.reset()
	stack.close_all()
	stack.open(&"main_menu")
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


## progress 0..1 while the world streams in.
func show_loading(progress: float, hint: String = "") -> void:
	if not _loading.visible:
		stack.close_all()
		_loading.begin()
	_loading.advance(progress, hint)


func show_game() -> void:
	_loading.finish()
	set_cinematic(false)
	_hud_layer.show()


## Continues from a save file, leaving the running game without saving it.
func load_slot(slot: String) -> void:
	if Game.state != Game.State.MENU:
		if slot == SaveSystem.AUTOSAVE_SLOT:
			SaveSystem.autosave_enabled = false
		abandon_requested.emit()
		for i in 3:
			await get_tree().process_frame
	if not SaveSlots.promote(slot):
		Events.notify.emit("Este registro não pôde ser lido.", &"warning")
		return
	continue_requested.emit()


# --- keys --------------------------------------------------------------------


func _input(event: InputEvent) -> void:
	InputGlyphs.observe(event)


func _unhandled_input(event: InputEvent) -> void:
	if not Game.is_playing() or not stack.is_empty():
		return
	for key: Array in [
		[&"pause", &"pause"],
		[&"map", &"map"],
		[&"inventory", &"inventory"],
		[&"phone", &"missions"]
	]:
		if event.is_action_pressed(key[0]) and (key[0] == &"pause" or not _is_cinematic):
			get_viewport().set_input_as_handled()
			open(key[1])
			return


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and stack != null:
		if Game.is_playing() and stack.is_empty() and DisplayServer.get_name() != "headless":
			if not OS.has_feature("editor") and not "--autostart" in OS.get_cmdline_user_args():
				open(&"pause")


func _on_stack_changed() -> void:
	var kind := stack.backdrop()
	_backdrop.visible = kind != &"none" and not stack.is_empty()
	(_backdrop.material as ShaderMaterial).set_shader_parameter("amount", 1.0)
	if Game.state in [Game.State.PLAYING, Game.State.PAUSED]:
		var wants := stack.wants_pause()
		if wants != (Game.state == Game.State.PAUSED):
			Game.set_paused(wants)
	_show_hud()


func _show_hud() -> void:
	hud.visible = stack.is_empty() or not stack.hides_hud()


# --- contract for other modules ----------------------------------------------


func open(id: StringName, params: Dictionary = {}) -> UiScreen:
	if Game.state not in [Game.State.PLAYING, Game.State.PAUSED]:
		return null
	return stack.open(id, params)


## True while a page or a question is open.
func is_busy() -> bool:
	return not stack.is_empty() or _loading.visible


func fade_out(seconds: float = 0.4) -> void:
	await _fade_to(1.0, seconds)


func fade_in(seconds: float = 0.4) -> void:
	await _fade_to(0.0, seconds)


func _fade_to(alpha: float, seconds: float) -> void:
	if _fade_tween != null:
		_fade_tween.kill()
	_fade_tween = create_tween()
	_fade_tween.tween_property(_fade, "color:a", alpha, maxf(seconds, 0.01))
	await get_tree().create_timer(seconds, true, false, true).timeout


## The mission overlay draws the bars; here the gauges go away.
func set_cinematic(on: bool) -> void:
	_is_cinematic = on
	hud.set_cinematic(on)


func show_banner(title: String, subtitle: String, kind: StringName = &"info") -> void:
	hud.messages.show_banner(title, subtitle, kind)


func say(speaker: String, text: String, seconds: float) -> void:
	hud.messages.say(speaker, text, seconds)


## Asks and waits. options: texts or {"text", "enabled"}. -1 when dismissed
## or out of time.
func choose(prompt: String, options: Array, timeout: float = 0.0) -> int:
	_answer = -1
	var list: Array = []
	for i in options.size():
		var option: Variant = options[i]
		var text: String = option["text"] if option is Dictionary else str(option)
		list.append({"text": text, "action": func() -> void: _answer = i})
	var page := open(&"confirm", {"title": prompt, "options": list})
	if page == null:
		return -1
	var left := timeout if timeout > 0.0 else INF
	while is_instance_valid(page) and page in stack.get_children() and stack.has(&"confirm"):
		await get_tree().process_frame
		left -= get_process_delta_time()
		if left <= 0.0:
			stack.close(page)
			break
	return _answer


func phone_message(contact: String, text: String) -> void:
	hud.messages.notice("%s: %s" % [contact, text], &"phone")


## Rings; lines are spoken one by one when answered.
func phone_call(contact: String, lines: Array) -> bool:
	var answer := await choose("%s está ligando" % contact, ["Atender", "Recusar"], 20.0)
	if answer != 0:
		return false
	for line: Variant in lines:
		var seconds := clampf(String(line).length() * 0.065, 2.0, 7.0)
		say(contact, String(line), seconds)
		await get_tree().create_timer(seconds, false).timeout
	return true


func set_waypoint(position: Vector3) -> void:
	marks.set_waypoint(position)


func clear_waypoint() -> void:
	marks.clear_waypoint()
