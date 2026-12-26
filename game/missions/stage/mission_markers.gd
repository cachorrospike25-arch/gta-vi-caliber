class_name MissionMarkers
extends Node3D
## Active objective markers: tells the maps through Events and shows a light
## column in the world near the player. Same id again moves the marker.

const MAIN := Color("E07A3F")
const SIDE := Color("4FC3BA")
const JOB := Color("E6CFA3")
const RACE := Color("F2C14E")
const DANGER := Color("D64545")
const PERSON := Color("7FB7E6")
const COLUMN_RANGE: float = 440.0
const CHECK_SECONDS: float = 0.4

## id -> {"id", "position", "label", "color", "radius", "column"}
var _entries: Dictionary = {}
var _nodes: Dictionary = {}
var _timer: float = 0.0


func put(
	id: StringName, position_value: Vector3, label: String, color: Color, radius: float = 2.5
) -> void:
	_entries[id] = {
		"id": id, "position": position_value, "label": label, "color": color, "radius": radius
	}
	if _nodes.has(id) and is_instance_valid(_nodes[id]):
		(_nodes[id] as Node3D).position = position_value
	Events.marker_added.emit(id, position_value, label, color)
	_timer = 0.0


## Follows something that moves; map listeners hear about it every 5 m.
func follow(id: StringName, position_value: Vector3) -> void:
	if not _entries.has(id):
		return
	var item: Dictionary = _entries[id]
	if _nodes.has(id) and is_instance_valid(_nodes[id]):
		(_nodes[id] as Node3D).position = position_value
	if (item["position"] as Vector3).distance_to(position_value) > 5.0:
		put(id, position_value, item["label"], item["color"], item["radius"])


func drop(id: StringName) -> void:
	if not _entries.has(id):
		return
	_entries.erase(id)
	_free_node(id)
	Events.marker_removed.emit(id)


func clear() -> void:
	for id: StringName in _entries.keys():
		drop(id)


func has(id: StringName) -> bool:
	return _entries.has(id)


## Copy for interfaces that open after the markers were announced.
func list() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for item: Dictionary in _entries.values():
		result.append(item.duplicate())
	return result


func tick(delta: float) -> void:
	_timer -= delta
	if _timer > 0.0 or not MissionHero.is_real():
		return
	_timer = CHECK_SECONDS
	var focus := MissionHero.position()
	for id: StringName in _entries:
		var item: Dictionary = _entries[id]
		var near: bool = (item["position"] as Vector3).distance_to(focus) < COLUMN_RANGE
		if near and item["radius"] > 0.0 and not is_instance_valid(_nodes.get(id)):
			var column := MissionWorldMarker.create(item["color"], item["radius"])
			column.position = item["position"]
			add_child(column)
			_nodes[id] = column
		elif not near:
			_free_node(id)


func _free_node(id: StringName) -> void:
	if is_instance_valid(_nodes.get(id)):
		(_nodes[id] as Node).queue_free()
	_nodes.erase(id)
