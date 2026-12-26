extends Node
## STUB (owner: Environment). Weather state (autoload `Weather`).
## ids: &"clear", &"cloudy", &"fog", &"rain", &"storm"

const IDS: Array[StringName] = [&"clear", &"cloudy", &"fog", &"rain", &"storm"]

var current: StringName = &"clear"
## 0..1 live values, smoothed by the module. Others only read them.
var rain: float = 0.0
var wetness: float = 0.0
var cloudiness: float = 0.1
var fog: float = 0.0
var wind: Vector3 = Vector3(2.0, 0.0, 1.0)


func _ready() -> void:
	SaveSystem.register("weather", self)


func set_weather(id: StringName, _instant: bool = false) -> void:
	if id == current or id not in IDS:
		return
	current = id
	Events.weather_changed.emit(id)


func reset_state() -> void:
	set_weather(&"clear", true)


func save_data() -> Dictionary:
	return {"current": current}


func load_data(data: Dictionary) -> void:
	set_weather(data.get("current", &"clear"), true)
