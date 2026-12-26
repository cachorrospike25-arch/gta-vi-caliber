extends Node
## STUB (owner: Missions). Campaign, side jobs, events (autoload `Missions`).

var active: StringName = &""
var completed: Array[StringName] = []


func _ready() -> void:
	SaveSystem.register("missions", self)


func is_completed(id: StringName) -> bool:
	return id in completed


func objective_text() -> String:
	return ""


## Called by Main once player and world exist.
func begin_session(_is_new_game: bool) -> void:
	pass


func reset_state() -> void:
	active = &""
	completed.clear()


func save_data() -> Dictionary:
	return {"completed": completed}


func load_data(data: Dictionary) -> void:
	completed.assign(data.get("completed", []))
