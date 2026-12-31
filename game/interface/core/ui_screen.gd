class_name UiScreen
extends Control
## One page of the interface. ScreenStack creates it, puts it on top, guards
## its focus and removes it. A new page extends this class, overrides build()
## and gets a line in ScreenCatalog (see docs/modules/interface.md).

## Id it was opened with and what the caller passed.
var id: StringName = &""
var params: Dictionary = {}
var stack: ScreenStack = null

## Stops the world while open. Pages that do not (phone, answers) only take
## the controls away from the player.
var pauses_game: bool = true
## The page below stays visible.
var is_dialog: bool = false
## The HUD stays visible.
var keeps_hud: bool = false
## What covers the running game behind the page: &"blur", &"dim", &"none".
var backdrop: StringName = &"blur"
## Pressing this action again closes the page (map key, inventory key).
var toggle_action: StringName = &""
## False while the page reads raw keys itself (rebinding).
var wants_focus: bool = true

var _last_focus: Control = null
var _footer: HintBar = null


## Creates the content. Called once, already inside the tree.
func build() -> void:
	pass


## The page is on top now: just opened, or the one above was closed.
func shown() -> void:
	pass


## Another page opened above this one, or this one is closing.
func covered() -> void:
	pass


func first_focus() -> Control:
	return UiKit.first_focusable(self)


## Footer: [[action, text], ...]. Call refresh_hints() when it changes.
func hints() -> Array:
	return [[&"ui_accept", "Selecionar"], [&"ui_cancel", "Voltar"]]


## Keys the page handles itself, before buttons see them. True when used.
func handle(_event: InputEvent) -> bool:
	return false


## Return false to stay open (leave a sub-mode or ask first).
func may_close() -> bool:
	return true


func close() -> void:
	stack.close(self)


## Standard page: title block, body and key hints. Returns the body.
func make_page(title: String, caption: String, extra: Control = null) -> VBoxContainer:
	var frame := ChartFrame.new()
	add_child(UiKit.full_rect(frame))
	var body := UiKit.vbox(0)
	UiKit.expand(body)
	var names := UiKit.vbox(
		-6, [UiKit.label(caption, &"Chart"), UiKit.label(title, &"ScreenTitle")]
	)
	var header := UiKit.hbox(24, [names, UiKit.spacer()])
	if extra != null:
		extra.size_flags_vertical = Control.SIZE_SHRINK_END
		header.add_child(extra)
	_footer = HintBar.new()
	var page := UiKit.vbox(16, [header, UiKit.rule(), body, _footer])
	var margin := UiKit.padded(page, 84, 46)
	margin.add_theme_constant_override("margin_bottom", 34)
	add_child(UiKit.full_rect(margin))
	refresh_hints()
	return body


func refresh_hints() -> void:
	if _footer != null:
		_footer.show_hints(hints())


# --- focus (used by ScreenStack) ---------------------------------------------


func remember_focus() -> void:
	var holder := get_viewport().gui_get_focus_owner()
	if holder != null and is_ancestor_of(holder):
		_last_focus = holder


func restore_focus() -> void:
	var target := _last_focus if can_hold_focus(_last_focus) else first_focus()
	if can_hold_focus(target):
		target.grab_focus()


## Is this control alive, inside the page, visible and enabled?
func can_hold_focus(control: Control) -> bool:
	if control == null or not is_instance_valid(control) or not is_ancestor_of(control):
		return false
	if not control.is_visible_in_tree() or control.focus_mode == Control.FOCUS_NONE:
		return false
	return not (control is BaseButton and (control as BaseButton).disabled)
