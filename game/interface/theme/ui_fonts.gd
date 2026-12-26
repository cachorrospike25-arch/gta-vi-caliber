class_name UiFonts
extends RefCounted
## Typefaces (all SIL Open Font License, texts in interface/fonts/OFL-*.txt).
## display: hull lettering for titles and big numbers. heading: condensed
## labels and buttons. body: running text. chart: engraved italic used for
## water and place names, as on printed nautical charts.

const DIR: String = "res://interface/fonts/"

static var _cache: Dictionary = {}


static func display() -> Font:
	return _variation(&"display", "big_shoulders_extrabold.ttf", 1)


static func display_light() -> Font:
	return _variation(&"display_light", "big_shoulders_semibold.ttf", 1)


## Upper-case labels with open tracking.
static func heading() -> Font:
	return _variation(&"heading", "barlow_condensed_semibold.ttf", 1)


static func heading_wide() -> Font:
	return _variation(&"heading_wide", "barlow_condensed_medium.ttf", 3)


static func body() -> Font:
	return _variation(&"body", "barlow_semi_condensed_regular.ttf", 0)


static func body_medium() -> Font:
	return _variation(&"body_medium", "barlow_semi_condensed_medium.ttf", 0)


static func body_bold() -> Font:
	return _variation(&"body_bold", "barlow_semi_condensed_semibold.ttf", 0)


static func chart() -> Font:
	return _variation(&"chart", "libre_caslon_italic.ttf", 0)


static func _variation(key: StringName, file: String, tracking: int) -> Font:
	if _cache.has(key):
		return _cache[key]
	var font := FontVariation.new()
	font.base_font = load(DIR + file)
	font.spacing_glyph = tracking
	# Tabular figures: money and clocks must not jitter while they change.
	font.opentype_features = {TextServerManager.get_primary_interface().name_to_tag("tnum"): 1}
	_cache[key] = font
	return font
