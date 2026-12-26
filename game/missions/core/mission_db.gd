class_name MissionDb
extends RefCounted
## Every mission of the game, read from the scripts in missions/data. Each
## of them has two constants: DATA (see docs/modules/missions.md) and SCENES
## (screenplay, see DialogueScript).

static var _missions: Dictionary = {}
static var _scenes: Dictionary = {}
static var _order: Array[StringName] = []
static var _dynamic: Dictionary = {}


static func all() -> Array[Dictionary]:
	_ensure()
	var result: Array[Dictionary] = []
	for id in _order:
		result.append(_missions[id])
	return result


static func of_kind(kind: StringName) -> Array[Dictionary]:
	return all().filter(func(mission: Dictionary) -> bool: return mission["kind"] == kind)


## {} when the id is unknown. Generated jobs are found here while they run.
static func get_mission(id: StringName) -> Dictionary:
	_ensure()
	return _missions.get(id, _dynamic.get(id, {}))


static func scene(id: StringName) -> Array:
	_ensure()
	if not _scenes.has(id):
		push_error("dialogue scene does not exist: %s" % id)
		return []
	return _scenes[id]


static func scenes() -> Dictionary:
	_ensure()
	return _scenes


## Missions built at run time (taxi, deliveries...).
static func add_dynamic(mission: Dictionary, screenplay: String = "") -> void:
	_ensure()
	_dynamic[mission["id"]] = mission
	_scenes.merge(DialogueScript.parse(screenplay, String(mission["id"])), true)


## "Ato II" for the campaign, the kind of work for the rest.
static func subtitle(mission: Dictionary) -> String:
	match mission["kind"]:
		&"main":
			var acts := ["", "Ato I  ·  Maré baixa", "Ato II  ·  Preamar", "Ato III  ·  Ressaca"]
			acts.append_array(["Ato IV  ·  Maré de ferro", "Epílogo"])
			return acts[mission["act"]]
		&"race":
			return "Corrida"
		&"job":
			return "Bico"
	return "História da ilha"


static func _ensure() -> void:
	if not _missions.is_empty():
		return
	for script: GDScript in MissionIndex.scripts():
		var constants := script.get_script_constant_map()
		var data: Dictionary = constants["DATA"]
		_missions[data["id"]] = data
		_order.append(data["id"])
		_scenes.merge(DialogueScript.parse(constants["SCENES"], String(data["id"])))
	_scenes.merge(DialogueScript.parse(SharedScenes.SCENES))
