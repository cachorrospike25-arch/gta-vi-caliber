extends Node
## STUB (owner: Economy). Vehicles the player owns (autoload `Garage`).
## Each entry: {"uid": int, "spec": StringName, "custom": Dictionary,
## "health": float, "garage": StringName}

var vehicles: Array[Dictionary] = []

var _next_uid: int = 1


func _ready() -> void:
	SaveSystem.register("garage", self)


func add_vehicle(spec_id: StringName, custom: Dictionary, garage_id: StringName) -> int:
	var uid := _next_uid
	_next_uid += 1
	vehicles.append(
		{"uid": uid, "spec": spec_id, "custom": custom, "health": 100.0, "garage": garage_id}
	)
	Events.garage_changed.emit()
	return uid


func reset_state() -> void:
	vehicles.clear()
	_next_uid = 1


func save_data() -> Dictionary:
	return {"vehicles": vehicles, "next_uid": _next_uid}


func load_data(data: Dictionary) -> void:
	vehicles.assign(data.get("vehicles", []))
	_next_uid = data.get("next_uid", 1)
	Events.garage_changed.emit()
