extends Node
## User settings (autoload `Settings`), stored in user://settings.cfg.
## Read with `Settings.value(&"key")`, write with `Settings.set_value`.

signal changed(key: StringName, value: Variant)

const PATH: String = "user://settings.cfg"
const DEFAULTS: Dictionary = {
	## 0 low, 1 medium, 2 high, 3 ultra
	&"quality": 2,
	&"render_scale": 1.0,
	&"fullscreen": false,
	&"vsync": true,
	&"fps_limit": 0,
	&"fov": 75.0,
	&"view_distance": 1.0,
	&"population_density": 1.0,
	&"traffic_density": 1.0,
	&"motion_blur": false,
	&"volume_master": 0.9,
	&"volume_music": 0.7,
	&"volume_sfx": 0.9,
	&"volume_ambience": 0.8,
	&"volume_voice": 0.9,
	&"mouse_sensitivity": 1.0,
	&"invert_y": false,
	&"subtitles": true,
	&"show_fps": false,
	&"hud_scale": 1.0,
}

var _values: Dictionary = DEFAULTS.duplicate()


func _ready() -> void:
	var file := ConfigFile.new()
	if file.load(PATH) != OK:
		return
	for key: StringName in DEFAULTS:
		var stored: Variant = file.get_value("settings", key, DEFAULTS[key])
		if typeof(stored) == typeof(DEFAULTS[key]):
			_values[key] = stored


func value(key: StringName) -> Variant:
	return _values.get(key, DEFAULTS.get(key))


func set_value(key: StringName, new_value: Variant) -> void:
	if _values.get(key) == new_value:
		return
	_values[key] = new_value
	changed.emit(key, new_value)
	save()


func reset() -> void:
	for key: StringName in DEFAULTS:
		set_value(key, DEFAULTS[key])


func save() -> void:
	var file := ConfigFile.new()
	for key: StringName in _values:
		file.set_value("settings", key, _values[key])
	file.save(PATH)
