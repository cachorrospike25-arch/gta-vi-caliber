class_name UiKit
extends RefCounted
## Small constructors that keep screen code short and every control on style.


static func label(text: String, variation: StringName = &"Body") -> Label:
	var result := Label.new()
	result.text = text
	result.theme_type_variation = variation
	result.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return result


## Label that breaks lines inside the width its parent gives it.
static func text(content: String, variation: StringName = &"Body", width: float = 0.0) -> Label:
	var result := label(content, variation)
	result.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	result.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	result.custom_minimum_size.x = width
	return result


## Label that ends in an ellipsis instead of pushing its neighbours away.
static func clipped(content: String, variation: StringName = &"Body") -> Label:
	var result := label(content, variation)
	result.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	result.clip_text = true
	result.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return result


static func button(
	content: String, pressed: Callable, variation: StringName = &"", icon_id: StringName = &""
) -> Button:
	var result := Button.new()
	result.text = content
	result.theme_type_variation = variation
	if icon_id != &"":
		result.icon = UiIcons.texture(icon_id)
	if pressed.is_valid():
		result.pressed.connect(pressed)
	make_focusable(result)
	return result


## Pointer and focus share one highlight: hovering takes the focus.
static func make_focusable(control: Control) -> void:
	control.focus_mode = Control.FOCUS_ALL
	control.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	control.mouse_entered.connect(
		func() -> void:
			if InputGlyphs.pointer_active and not _is_disabled(control):
				control.grab_focus()
	)
	control.focus_entered.connect(func() -> void: Sound.play(&"ui_focus", -8.0))
	if control is BaseButton:
		(control as BaseButton).pressed.connect(func() -> void: Sound.play(&"ui_select"))


static func _is_disabled(control: Control) -> bool:
	return control is BaseButton and (control as BaseButton).disabled


static func icon(id: StringName, side: float = 32.0, tint: Color = UiPalette.IVORY) -> TextureRect:
	return picture(UiIcons.texture(id), side, tint)


static func picture(
	texture: Texture2D, side: float, tint: Color = Color.WHITE
) -> TextureRect:
	var result := TextureRect.new()
	result.texture = texture
	result.modulate = tint
	result.custom_minimum_size = Vector2(side, side)
	result.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	result.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	result.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	result.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	result.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return result


static func hbox(gap: int = 14, children: Array[Control] = []) -> HBoxContainer:
	var result := HBoxContainer.new()
	result.add_theme_constant_override("separation", gap)
	result.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return _filled(result, children)


static func vbox(gap: int = 10, children: Array[Control] = []) -> VBoxContainer:
	var result := VBoxContainer.new()
	result.add_theme_constant_override("separation", gap)
	result.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return _filled(result, children)


static func grid(columns: int, gap: int = 12) -> GridContainer:
	var result := GridContainer.new()
	result.columns = columns
	result.add_theme_constant_override("h_separation", gap)
	result.add_theme_constant_override("v_separation", gap)
	return result


static func _filled(box: BoxContainer, children: Array[Control]) -> BoxContainer:
	for child in children:
		box.add_child(child)
	return box


static func panel(variation: StringName = &"", child: Control = null) -> PanelContainer:
	var result := PanelContainer.new()
	result.theme_type_variation = variation
	if child != null:
		result.add_child(child)
	return result


static func padded(child: Control, horizontal: int, vertical: int) -> MarginContainer:
	var result := MarginContainer.new()
	for side: String in ["left", "right"]:
		result.add_theme_constant_override("margin_" + side, horizontal)
	for side: String in ["top", "bottom"]:
		result.add_theme_constant_override("margin_" + side, vertical)
	result.mouse_filter = Control.MOUSE_FILTER_IGNORE
	result.add_child(child)
	return result


static func spacer(width: float = 0.0, height: float = 0.0) -> Control:
	var result := Control.new()
	result.mouse_filter = Control.MOUSE_FILTER_IGNORE
	result.custom_minimum_size = Vector2(width, height)
	if width == 0.0 and height == 0.0:
		expand(result)
	return result


static func rule() -> HSeparator:
	var result := HSeparator.new()
	result.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return result


static func expand(control: Control, horizontal: bool = true, vertical: bool = true) -> Control:
	if horizontal:
		control.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if vertical:
		control.size_flags_vertical = Control.SIZE_EXPAND_FILL
	return control


static func scroll(child: Control) -> ScrollContainer:
	var result := ScrollContainer.new()
	result.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	result.follow_focus = true
	result.add_child(child)
	child.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return expand(result)


static func full_rect(control: Control) -> Control:
	control.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return control


## One "name ........ value" line.
static func fact(title: String, value: String, tint: Color = UiPalette.IVORY) -> HBoxContainer:
	var name_label := clipped(title, &"Small")
	var value_label := label(value, &"BodyStrong")
	value_label.add_theme_color_override("font_color", tint)
	return hbox(12, [name_label, value_label])


static func clear(parent: Node) -> void:
	for child in parent.get_children():
		parent.remove_child(child)
		child.queue_free()


## First visible, enabled, focusable control below a node (depth first).
static func first_focusable(root: Node) -> Control:
	for child in root.get_children():
		var control := child as Control
		if control != null:
			if not control.visible:
				continue
			if control.focus_mode == Control.FOCUS_ALL and not _is_disabled(control):
				return control
		var found := first_focusable(child)
		if found != null:
			return found
	return null


## Makes up/down (or left/right) wrap around inside a list of controls.
static func wrap_focus(controls: Array[Control], horizontal: bool = false) -> void:
	for i in controls.size():
		var before := controls[(i - 1 + controls.size()) % controls.size()].get_path()
		var after := controls[(i + 1) % controls.size()].get_path()
		if horizontal:
			controls[i].focus_neighbor_left = before
			controls[i].focus_neighbor_right = after
		else:
			controls[i].focus_neighbor_top = before
			controls[i].focus_neighbor_bottom = after
