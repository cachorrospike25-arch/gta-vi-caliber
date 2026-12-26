class_name OptionalApi
extends RefCounted
## Bridges to classes other modules may or may not ship (Effects,
## WaterSurface). Looked up once by class_name, so this module compiles and
## runs on its own and upgrades itself after a merge.

static var _scripts: Dictionary = {}
static var _water_style: int = -1


## The script behind a class_name, or null when the build does not have it.
static func find(class_id: StringName) -> Script:
	if _scripts.has(class_id):
		return _scripts[class_id]
	var found: Script = null
	for entry: Dictionary in ProjectSettings.get_global_class_list():
		if entry["class"] == class_id:
			found = load(entry["path"])
			break
	_scripts[class_id] = found
	return found


## Does `class_id` exist with a static method of that name?
static func has_static(class_id: StringName, method: StringName) -> bool:
	return not method_info(class_id, method).is_empty()


static func method_info(class_id: StringName, method: StringName) -> Dictionary:
	var script := find(class_id)
	if script == null:
		return {}
	for info: Dictionary in script.get_script_method_list():
		if info["name"] == method:
			return info
	return {}


## Wave height at a point. Accepts height_at(x, z) and height_at(position).
static func water_height(position: Vector3, calm_level: float) -> float:
	if _water_style < 0:
		var info := method_info(&"WaterSurface", &"height_at")
		_water_style = 0
		if not info.is_empty():
			var first: Dictionary = info["args"][0] if not info["args"].is_empty() else {}
			_water_style = 2 if first.get("type", TYPE_NIL) == TYPE_VECTOR3 else 1
	if _water_style == 0:
		return calm_level
	var script := find(&"WaterSurface")
	var level: Variant = (
		script.call(&"height_at", position)
		if _water_style == 2
		else script.call(&"height_at", position.x, position.z)
	)
	return float(level) if level is float or level is int else calm_level
