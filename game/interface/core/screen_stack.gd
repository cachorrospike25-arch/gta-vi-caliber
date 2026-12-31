class_name ScreenStack
extends Control
## Pages on top of each other. Opens and closes them with a short transition,
## gives the focus back to where it was and never lets it get lost, and
## routes the back, toggle and pause keys.

## A page opened or closed; the top may be null now.
signal changed

const OPEN_SECONDS: float = 0.18
const CLOSE_SECONDS: float = 0.12
const SLIDE: float = 26.0

var _screens: Array[UiScreen] = []


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func top() -> UiScreen:
	return _screens.back() if not _screens.is_empty() else null


func is_empty() -> bool:
	return _screens.is_empty()


func has(id: StringName) -> bool:
	return _screens.any(func(screen: UiScreen) -> bool: return screen.id == id)


func depth() -> int:
	return _screens.size()


func wants_pause() -> bool:
	return _screens.any(func(screen: UiScreen) -> bool: return screen.pauses_game)


func hides_hud() -> bool:
	return _screens.any(func(screen: UiScreen) -> bool: return not screen.keeps_hud)


## Backdrop of the lowest page that wants one.
func backdrop() -> StringName:
	for screen in _screens:
		if screen.backdrop != &"none":
			return screen.backdrop
	return &"none"


# --- opening and closing -----------------------------------------------------


func open(id: StringName, params: Dictionary = {}) -> UiScreen:
	var screen := ScreenCatalog.create(id)
	if screen != null:
		push(screen, params)
	return screen


func push(screen: UiScreen, params: Dictionary = {}) -> void:
	var below := top()
	if below != null:
		below.remember_focus()
		below.covered()
		_set_enabled(below, false)
		if not screen.is_dialog:
			_fade_away(below, func() -> void: below.visible = below == top())
	screen.params = params
	screen.stack = self
	_screens.append(screen)
	add_child(UiKit.full_rect(screen))
	screen.build()
	screen.shown()
	UiSound.hush()
	UiSound.opened()
	if screen.wants_focus:
		screen.restore_focus()
	_appear(screen)
	changed.emit()


## Closes one page (default: the top). False when it refused.
func close(screen: UiScreen = null) -> bool:
	var target := screen if screen != null else top()
	if target == null or target not in _screens or not target.may_close():
		return false
	var was_top := target == top()
	_drop(target)
	if was_top:
		_reveal()
	changed.emit()
	return true


func close_all() -> void:
	if _screens.is_empty():
		return
	while not _screens.is_empty():
		_drop(top())
	changed.emit()


func _drop(screen: UiScreen) -> void:
	_screens.erase(screen)
	screen.covered()
	_set_enabled(screen, false)
	UiSound.closed()
	_fade_away(screen, screen.queue_free)


func _reveal() -> void:
	var screen := top()
	if screen == null:
		return
	_set_enabled(screen, true)
	screen.visible = true
	screen.shown()
	UiSound.hush()
	if screen.wants_focus:
		screen.restore_focus()
	_appear(screen, false)


## A covered page keeps its looks but cannot be clicked or focused.
func _set_enabled(screen: UiScreen, enabled: bool) -> void:
	screen.focus_behavior_recursive = (
		Control.FOCUS_BEHAVIOR_INHERITED if enabled else Control.FOCUS_BEHAVIOR_DISABLED
	)
	screen.mouse_behavior_recursive = (
		Control.MOUSE_BEHAVIOR_INHERITED if enabled else Control.MOUSE_BEHAVIOR_DISABLED
	)


# --- transitions -------------------------------------------------------------


func _appear(screen: UiScreen, slide: bool = true) -> void:
	var tween := _tween_of(screen)
	if slide:
		screen.modulate.a = 0.0
		if not screen.is_dialog and not UiPrefs.read(&"reduce_motion"):
			screen.position.x = SLIDE
	tween.tween_property(screen, "modulate:a", 1.0, OPEN_SECONDS)
	tween.tween_property(screen, "position:x", 0.0, OPEN_SECONDS)


func _fade_away(screen: UiScreen, done: Callable) -> void:
	var tween := _tween_of(screen)
	tween.tween_property(screen, "modulate:a", 0.0, CLOSE_SECONDS)
	tween.chain().tween_callback(done)


## One running transition per page: a new one replaces the old.
func _tween_of(screen: UiScreen) -> Tween:
	var running: Variant = screen.get_meta(&"tween") if screen.has_meta(&"tween") else null
	if running is Tween and (running as Tween).is_valid():
		(running as Tween).kill()
	var tween := screen.create_tween().set_parallel().set_ignore_time_scale()
	tween.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	screen.set_meta(&"tween", tween)
	return tween


# --- keys and focus ----------------------------------------------------------


func _input(event: InputEvent) -> void:
	var screen := top()
	if screen == null or not is_visible_in_tree():
		return
	if screen.handle(event):
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		UiSound.back()
		close()
	elif screen.toggle_action != &"" and event.is_action_pressed(screen.toggle_action):
		get_viewport().set_input_as_handled()
		close()
	elif event.is_action_pressed(&"pause") and Game.state == Game.State.PAUSED:
		get_viewport().set_input_as_handled()
		close_all()


func _process(_delta: float) -> void:
	var screen := top()
	if screen == null or not screen.wants_focus:
		return
	var holder := get_viewport().gui_get_focus_owner()
	if not screen.can_hold_focus(holder):
		UiSound.hush()
		screen.restore_focus()
