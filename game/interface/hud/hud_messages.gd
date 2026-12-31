class_name HudMessages
extends Control
## Everything the game says in words: objective, notices, subtitles, the
## interaction prompt, the region name and the large banner.

const NOTICE_SECONDS: float = 5.5
const MAX_NOTICES: int = 5
const NOTICE_ICONS: Dictionary = {
	&"success": &"check", &"warning": &"warning", &"money": &"cash", &"phone": &"message"
}

var _notices: VBoxContainer
var _objective: PanelContainer
var _objective_label: Label
var _subtitle: PanelContainer
var _speaker: Label
var _line: Label
var _line_left: float = 0.0
var _prompt: PanelContainer
var _prompt_row: HBoxContainer
var _prompt_shown: Array = []
var _region: Label
var _region_tween: Tween
var _banner: VBoxContainer
var _banner_title: Label
var _banner_text: Label
var _banner_tween: Tween


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _ready() -> void:
	_notices = UiKit.vbox(8)
	_notices.position = Vector2(0, 118)
	_notices.custom_minimum_size.x = 460.0
	add_child(_notices)
	_objective_label = UiKit.text("", &"BodyStrong", 400.0)
	var heading := UiKit.label("OBJETIVO", &"Caption")
	_objective = UiKit.panel(&"HudCard", UiKit.vbox(0, [heading, _objective_label]))
	_objective.hide()
	add_child(_objective)
	_build_subtitle()
	_prompt_row = UiKit.hbox(12)
	_prompt = UiKit.panel(&"Strip", _prompt_row)
	_prompt.hide()
	_pin(_prompt, 0.5, 1.0, -250.0)
	_region = UiKit.label("", &"ScreenTitle")
	_region.modulate.a = 0.0
	_region.add_theme_color_override("font_shadow_color", UiPalette.DEEP)
	_region.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	_region.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_region.offset_top = -270.0
	add_child(_region)
	_build_banner()
	Events.notify.connect(notice)
	Events.subtitle.connect(say)
	Events.mission_objective_changed.connect(
		func(_id: StringName, text: String) -> void: set_objective(text)
	)
	Events.mission_completed.connect(func(_id: StringName) -> void: set_objective(""))
	Events.mission_failed.connect(func(_id: StringName, _why: String) -> void: set_objective(""))
	Events.player_entered_region.connect(
		func(_id: StringName, title: String) -> void: show_region(title)
	)


func reset() -> void:
	UiKit.clear(_notices)
	set_objective("")
	_line_left = 0.0
	_subtitle.hide()
	_prompt.hide()
	_banner.modulate.a = 0.0


## Anchors a control that grows from its middle.
func _pin(control: Control, x: float, y: float, offset: float) -> void:
	control.anchor_left = x
	control.anchor_right = x
	control.anchor_top = y
	control.anchor_bottom = y
	control.offset_top = offset
	control.offset_bottom = offset
	control.grow_horizontal = Control.GROW_DIRECTION_BOTH
	control.grow_vertical = Control.GROW_DIRECTION_BEGIN
	control.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(control)


func _build_subtitle() -> void:
	_speaker = UiKit.label("", &"Accent")
	_line = UiKit.text("", &"BodyStrong", 820.0)
	_line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_speaker.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_subtitle = UiKit.panel(&"Strip", UiKit.vbox(0, [_speaker, _line]))
	_subtitle.hide()
	_pin(_subtitle, 0.5, 1.0, -70.0)


func _build_banner() -> void:
	_banner_title = UiKit.label("", &"Title")
	_banner_text = UiKit.label("", &"Chart")
	for label: Label in [_banner_title, _banner_text]:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.add_theme_color_override("font_shadow_color", UiPalette.DEEP)
		label.add_theme_constant_override("shadow_offset_y", 3)
	_banner = UiKit.vbox(0, [_banner_title, _banner_text])
	_banner.modulate.a = 0.0
	_pin(_banner, 0.5, 0.36, 0.0)


# --- showing -----------------------------------------------------------------


func notice(text: String, kind: StringName = &"info") -> void:
	var tint := UiPalette.for_kind(kind)
	var icon := UiKit.icon(NOTICE_ICONS.get(kind, &"info"), 28.0, tint)
	var card := UiKit.panel(&"HudCard", UiKit.hbox(14, [icon, UiKit.text(text, &"Body", 360.0)]))
	_notices.add_child(card)
	while _notices.get_child_count() > MAX_NOTICES:
		var oldest := _notices.get_child(0)
		_notices.remove_child(oldest)
		oldest.queue_free()
	Sound.play(&"ui_notify", -6.0)
	card.modulate.a = 0.0
	var tween := card.create_tween()
	tween.tween_property(card, "modulate:a", 1.0, 0.2)
	tween.tween_interval(NOTICE_SECONDS)
	tween.tween_property(card, "modulate:a", 0.0, 0.5)
	tween.tween_callback(card.queue_free)


func set_objective(text: String) -> void:
	_objective_label.text = text
	_objective.visible = not text.is_empty()


func say(speaker: String, text: String, seconds: float) -> void:
	if not bool(Settings.value(&"subtitles")):
		return
	_speaker.text = speaker
	_speaker.visible = not speaker.is_empty()
	_line.text = text
	_line.add_theme_font_size_override(
		"font_size", roundi(24.0 * float(UiPrefs.read(&"subtitle_size")))
	)
	_line_left = seconds
	_subtitle.show()


## The region name and the objective would sit on the dialogue box.
func set_cinematic(on: bool) -> void:
	_region.visible = not on
	_objective.visible = not on and not _objective_label.text.is_empty()


func show_region(title: String) -> void:
	_region.text = title
	if _region_tween != null:
		_region_tween.kill()
	_region_tween = create_tween()
	_region_tween.tween_property(_region, "modulate:a", 1.0, 0.6)
	_region_tween.tween_interval(3.2)
	_region_tween.tween_property(_region, "modulate:a", 0.0, 1.0)


## kind: &"success", &"fail", &"info"
func show_banner(title: String, subtitle: String, kind: StringName) -> void:
	_banner_title.text = title
	_banner_text.text = subtitle
	var tint := UiPalette.IVORY
	if kind == &"success":
		tint = UiPalette.TEAL_BRIGHT
	elif kind == &"fail":
		tint = UiPalette.RUST_BRIGHT
	_banner_title.add_theme_color_override("font_color", tint)
	if _banner_tween != null:
		_banner_tween.kill()
	_banner_tween = create_tween()
	_banner_tween.tween_property(_banner, "modulate:a", 1.0, 0.4)
	_banner_tween.tween_interval(3.0)
	_banner_tween.tween_property(_banner, "modulate:a", 0.0, 0.8)


func _process(delta: float) -> void:
	if _line_left > 0.0:
		_line_left -= delta
		if _line_left <= 0.0:
			_subtitle.hide()
	_show_prompt()


func _show_prompt() -> void:
	var player := Game.player
	var text := player.interaction_prompt if player != null and Game.is_playing() else ""
	_prompt.visible = not text.is_empty()
	if text.is_empty():
		_prompt_shown = []
		return
	var wanted := [player.interaction_action, text]
	if wanted == _prompt_shown:
		return
	_prompt_shown = wanted
	UiKit.clear(_prompt_row)
	_prompt_row.add_child(KeyGlyph.create(wanted[0], 34.0))
	_prompt_row.add_child(UiKit.label(text, &"BodyStrong"))
