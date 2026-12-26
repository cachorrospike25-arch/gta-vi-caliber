extends Node
## STUB (owner: Police). Wanted state of the player (autoload `Police`).

const MAX_LEVEL: int = 5

## 0..5 stars.
var level: int = 0
## &"none", &"pursuit", &"search"
var state: StringName = &"none"
## Missions can switch the police off.
var enabled: bool = true


func _ready() -> void:
	SaveSystem.register("police", self)


func set_level(new_level: int) -> void:
	var clamped := clampi(new_level, 0, MAX_LEVEL)
	if clamped == level:
		return
	level = clamped
	state = &"none" if level == 0 else &"pursuit"
	Events.wanted_level_changed.emit(level)
	Events.wanted_state_changed.emit(state)


func clear() -> void:
	set_level(0)


func reset_state() -> void:
	clear()


## Heat is not kept between sessions.
func save_data() -> Dictionary:
	return {}


func load_data(_data: Dictionary) -> void:
	clear()
