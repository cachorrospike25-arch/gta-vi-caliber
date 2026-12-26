class_name UiTheme
extends RefCounted
## Builds the one Theme every screen inherits. Type variations carry the
## design system: labels (Title, Heading, Caption, Chart...), buttons
## (Primary, Ghost, Tab, Row, Danger) and panels (Card, Sheet, Strip).

const LINE := Color(0.95, 0.93, 0.88, 0.26)
const LINE_SOFT := Color(0.95, 0.93, 0.88, 0.12)

static var _theme: Theme


static func shared() -> Theme:
	if _theme == null:
		_theme = _build()
	return _theme


## Hairlines must stay one physical pixel wide whatever the window size.
static func set_pixel_size(virtual_units: float) -> void:
	if is_equal_approx(ChartStyleBox.hairline, virtual_units):
		return
	ChartStyleBox.hairline = virtual_units
	if _theme != null:
		_theme.emit_changed()


static func _build() -> Theme:
	var theme := Theme.new()
	theme.default_font = UiFonts.body()
	theme.default_font_size = 22
	_labels(theme)
	_buttons(theme)
	_panels(theme)
	_inputs(theme)
	_bars(theme)
	return theme


static func _labels(theme: Theme) -> void:
	theme.set_color("font_color", "Label", UiPalette.IVORY)
	theme.set_constant("line_spacing", "Label", 2)
	_label(theme, &"Title", UiFonts.display(), 72, UiPalette.IVORY)
	_label(theme, &"ScreenTitle", UiFonts.display(), 52, UiPalette.IVORY)
	_label(theme, &"Number", UiFonts.display(), 40, UiPalette.IVORY)
	_label(theme, &"Heading", UiFonts.heading(), 28, UiPalette.IVORY)
	_label(theme, &"Subheading", UiFonts.heading(), 23, UiPalette.SAND)
	_label(theme, &"Caption", UiFonts.heading_wide(), 18, UiPalette.STEEL_300)
	_label(theme, &"Body", UiFonts.body(), 22, UiPalette.IVORY_SOFT)
	_label(theme, &"BodyStrong", UiFonts.body_bold(), 22, UiPalette.IVORY)
	_label(theme, &"Small", UiFonts.body_medium(), 19, UiPalette.STEEL_300)
	_label(theme, &"Chart", UiFonts.chart(), 22, UiPalette.SAND)
	_label(theme, &"ChartSmall", UiFonts.chart(), 18, UiPalette.STEEL_300)
	_label(theme, &"Accent", UiFonts.heading(), 23, UiPalette.RUST_BRIGHT)
	theme.set_type_variation("Rich", "RichTextLabel")
	theme.set_color("default_color", "RichTextLabel", UiPalette.IVORY_SOFT)
	theme.set_font("normal_font", "RichTextLabel", UiFonts.body())
	theme.set_font("bold_font", "RichTextLabel", UiFonts.body_bold())
	theme.set_font("italics_font", "RichTextLabel", UiFonts.chart())
	for size: String in ["normal_font_size", "bold_font_size", "italics_font_size"]:
		theme.set_font_size(size, "RichTextLabel", 22)
	theme.set_constant("line_separation", "RichTextLabel", 5)


static func _label(theme: Theme, id: StringName, font: Font, size: int, color: Color) -> void:
	theme.set_type_variation(id, "Label")
	theme.set_font("font", id, font)
	theme.set_font_size("font_size", id, size)
	theme.set_color("font_color", id, color)


static func _buttons(theme: Theme) -> void:
	var idle := ChartStyleBox.make(Color(UiPalette.STEEL_700, 0.82), LINE)
	var hot := ChartStyleBox.make(UiPalette.STEEL_500, UiPalette.IVORY)
	var down := ChartStyleBox.make(UiPalette.RUST, UiPalette.IVORY)
	var off := ChartStyleBox.make(Color(UiPalette.STEEL_800, 0.5), LINE_SOFT)
	_button(theme, &"Button", [idle, hot, down, off], Vector2(24, 11), 24)
	theme.set_stylebox("focus", "Button", _focus_box())

	idle = ChartStyleBox.make(UiPalette.RUST, Color(UiPalette.RUST_BRIGHT, 0.9))
	hot = ChartStyleBox.make(UiPalette.RUST_BRIGHT, UiPalette.IVORY)
	down = ChartStyleBox.make(UiPalette.RUST_DARK, UiPalette.IVORY)
	off = ChartStyleBox.make(Color(UiPalette.STEEL_700, 0.7), LINE_SOFT)
	_button(theme, &"PrimaryButton", [idle, hot, down, off], Vector2(28, 13), 26)

	idle = ChartStyleBox.make(Color.TRANSPARENT)
	hot = ChartStyleBox.make(Color(UiPalette.IVORY, 0.1)).with_accent(UiPalette.RUST_BRIGHT)
	down = ChartStyleBox.make(Color(UiPalette.RUST, 0.6)).with_accent(UiPalette.IVORY)
	off = ChartStyleBox.make(Color.TRANSPARENT)
	_button(theme, &"GhostButton", [idle, hot, down, off], Vector2(20, 10), 24)
	theme.set_stylebox("focus", "GhostButton", hot.duplicate())
	_button(theme, &"MenuButton2", [idle, hot, down, off], Vector2(26, 8), 40)
	theme.set_font("font", "MenuButton2", UiFonts.display_light())
	theme.set_stylebox("focus", "MenuButton2", hot.duplicate())

	idle = ChartStyleBox.make(Color(UiPalette.STEEL_800, 0.72), LINE_SOFT)
	hot = ChartStyleBox.make(Color(UiPalette.STEEL_500, 0.9), LINE).with_accent(
		UiPalette.RUST_BRIGHT
	)
	down = ChartStyleBox.make(UiPalette.STEEL_500, UiPalette.IVORY).with_accent(UiPalette.IVORY)
	off = ChartStyleBox.make(Color(UiPalette.STEEL_900, 0.6), LINE_SOFT)
	_button(theme, &"RowButton", [idle, hot, down, off], Vector2(18, 10), 23)
	theme.set_stylebox("focus", "RowButton", _focus_box())

	idle = ChartStyleBox.make(Color.TRANSPARENT)
	hot = ChartStyleBox.make(Color(UiPalette.IVORY, 0.08))
	down = ChartStyleBox.make(Color(UiPalette.IVORY, 0.06)).with_accent(
		UiPalette.RUST_BRIGHT, SIDE_BOTTOM
	)
	_button(theme, &"TabButton", [idle, hot, down, idle], Vector2(22, 12), 25)
	theme.set_color("font_color", "TabButton", UiPalette.STEEL_300)
	theme.set_color("font_pressed_color", "TabButton", UiPalette.IVORY)

	idle = ChartStyleBox.make(Color(UiPalette.STEEL_700, 0.82), Color(UiPalette.DANGER, 0.7))
	hot = ChartStyleBox.make(UiPalette.DANGER, UiPalette.IVORY)
	_button(theme, &"DangerButton", [idle, hot, hot, off], Vector2(24, 11), 24)


static func _button(
	theme: Theme, id: StringName, boxes: Array[ChartStyleBox], margins: Vector2, size: int
) -> void:
	if id != &"Button":
		theme.set_type_variation(id, "Button")
	var names := PackedStringArray(["normal", "hover", "pressed", "disabled"])
	for i in names.size():
		var box: ChartStyleBox = boxes[i].duplicate()
		theme.set_stylebox(names[i], id, box.with_margins(margins.x, margins.y))
	theme.set_stylebox("hover_pressed", id, theme.get_stylebox("pressed", id))
	theme.set_font("font", id, UiFonts.heading())
	theme.set_font_size("font_size", id, size)
	theme.set_color("font_color", id, UiPalette.IVORY)
	theme.set_color("font_hover_color", id, Color.WHITE)
	theme.set_color("font_focus_color", id, Color.WHITE)
	theme.set_color("font_pressed_color", id, Color.WHITE)
	theme.set_color("font_hover_pressed_color", id, Color.WHITE)
	theme.set_color("font_disabled_color", id, UiPalette.STEEL_400)
	theme.set_color("icon_disabled_color", id, UiPalette.STEEL_400)
	theme.set_constant("h_separation", id, 14)
	theme.set_constant("icon_max_width", id, 30)


static func _focus_box() -> ChartStyleBox:
	var box := ChartStyleBox.make(Color.TRANSPARENT, UiPalette.RUST_BRIGHT)
	box.line_width = 2.0
	return box.with_ticks(UiPalette.IVORY, 14.0)


static func _panels(theme: Theme) -> void:
	var plain := ChartStyleBox.make(Color(UiPalette.STEEL_900, 0.92), LINE)
	theme.set_stylebox("panel", "PanelContainer", plain.with_margins(20, 16))
	theme.set_stylebox("panel", "Panel", plain)
	var sheet := ChartStyleBox.make(Color(UiPalette.STEEL_900, 0.95), LINE)
	sheet.with_inner(LINE_SOFT, 6.0).with_ticks(Color(UiPalette.IVORY, 0.8), 18.0)
	_panel(theme, &"Sheet", sheet.with_margins(34, 28))
	var card := ChartStyleBox.make(Color(UiPalette.STEEL_800, 0.88), LINE_SOFT)
	_panel(theme, &"Card", card.with_margins(20, 16))
	var note := ChartStyleBox.make(Color(UiPalette.STEEL_900, 0.86))
	_panel(theme, &"HudCard", note.with_accent(UiPalette.RUST_BRIGHT).with_margins(20, 12))
	var strip := ChartStyleBox.make(Color(UiPalette.DEEP, 0.9), LINE_SOFT)
	_panel(theme, &"Strip", strip.with_margins(48, 10))
	_panel(theme, &"Bare", StyleBoxEmpty.new())


static func _panel(theme: Theme, id: StringName, box: StyleBox) -> void:
	theme.set_type_variation(id, "PanelContainer")
	theme.set_stylebox("panel", id, box)


static func _inputs(theme: Theme) -> void:
	var field := ChartStyleBox.make(Color(UiPalette.DEEP, 0.9), LINE).with_margins(16, 10)
	theme.set_stylebox("normal", "LineEdit", field)
	theme.set_stylebox("focus", "LineEdit", _focus_box())
	theme.set_color("font_color", "LineEdit", UiPalette.IVORY)
	theme.set_color("font_placeholder_color", "LineEdit", UiPalette.STEEL_400)
	theme.set_color("caret_color", "LineEdit", UiPalette.RUST_BRIGHT)
	theme.set_font_size("font_size", "LineEdit", 24)
	var tooltip := ChartStyleBox.make(UiPalette.DEEP, LINE).with_margins(14, 8)
	theme.set_stylebox("panel", "TooltipPanel", tooltip)
	theme.set_color("font_color", "TooltipLabel", UiPalette.IVORY)
	theme.set_font_size("font_size", "TooltipLabel", 19)


static func _bars(theme: Theme) -> void:
	for kind: String in ["VScrollBar", "HScrollBar"]:
		var track := ChartStyleBox.make(Color(UiPalette.IVORY, 0.05)).with_margins(3, 3)
		var grip := ChartStyleBox.make(Color(UiPalette.IVORY, 0.32)).with_margins(3, 3)
		var grip_hot := ChartStyleBox.make(UiPalette.RUST_BRIGHT).with_margins(3, 3)
		theme.set_stylebox("scroll", kind, track)
		theme.set_stylebox("scroll_focus", kind, track)
		theme.set_stylebox("grabber", kind, grip)
		theme.set_stylebox("grabber_highlight", kind, grip_hot)
		theme.set_stylebox("grabber_pressed", kind, grip_hot)
	var rule := StyleBoxLine.new()
	rule.color = LINE
	theme.set_stylebox("separator", "HSeparator", rule)
	var upright := StyleBoxLine.new()
	upright.color = LINE
	upright.vertical = true
	theme.set_stylebox("separator", "VSeparator", upright)
	theme.set_stylebox(
		"background", "ProgressBar", ChartStyleBox.make(Color(UiPalette.DEEP, 0.8), LINE)
	)
	theme.set_stylebox("fill", "ProgressBar", ChartStyleBox.make(UiPalette.RUST_BRIGHT))
	theme.set_color("font_color", "ProgressBar", Color.TRANSPARENT)
	theme.set_stylebox("focus", "ScrollContainer", StyleBoxEmpty.new())
