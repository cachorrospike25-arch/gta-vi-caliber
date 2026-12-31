class_name UiPrefs
extends RefCounted
## Options this module adds on top of Settings.DEFAULTS (accessibility, HUD,
## controls). They live in the same store and file, so every module reads them
## with `Settings.value(&"camera_shake")`; UiPrefs.read() adds the default.

const DEFAULTS: Dictionary = {
	## &"windowed", &"borderless" or &"fullscreen"
	&"window_mode": &"windowed",
	&"window_size": Vector2i(1920, 1080),
	&"brightness": 1.0,
	&"ui_scale": 1.0,
	&"mute_unfocused": true,
	## Changed bindings only: action -> Array of KeyBindings texts.
	&"bindings": {},
	## &"auto", &"xbox", &"playstation" or &"nintendo"
	&"glyph_style": &"auto",
	## Names on key caps: &"pt", &"en" or &"symbols"
	&"key_names": &"pt",
	&"reduce_motion": false,
	&"stick_sensitivity": 1.0,
	&"invert_x": false,
	&"vibration": true,
	&"toggle_aim": false,
	&"toggle_sprint": false,
	&"toggle_crouch": true,
	&"camera_shake": 1.0,
	&"flash_effects": true,
	&"subtitle_size": 1.0,
	&"subtitle_background": true,
	&"hud_safe_area": 0.02,
	&"hud_autohide": true,
	&"minimap_rotates": true,
	&"minimap_range": 1.0,
	&"colorblind_markers": false,
	&"show_hints": true,
	&"crosshair": true,
}


## Loads the stored values of the extra keys into Settings (call once).
static func restore() -> void:
	var file := ConfigFile.new()
	var found := file.load(Settings.PATH) == OK
	for key: StringName in DEFAULTS:
		var stored: Variant = DEFAULTS[key]
		if found:
			stored = file.get_value("settings", key, DEFAULTS[key])
		if typeof(stored) != typeof(DEFAULTS[key]):
			stored = DEFAULTS[key]
		if Settings.value(key) == null:
			Settings.set_value(key, stored)


static func read(key: StringName) -> Variant:
	var stored: Variant = Settings.value(key)
	return DEFAULTS.get(key) if stored == null else stored


static func reset() -> void:
	for key: StringName in DEFAULTS:
		Settings.set_value(key, DEFAULTS[key])
