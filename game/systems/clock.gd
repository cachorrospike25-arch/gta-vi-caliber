extends Node
## World clock (autoload `Clock`). One game day lasts REAL_SECONDS_PER_DAY.

const REAL_SECONDS_PER_DAY: float = 48.0 * 60.0
const MINUTES_PER_DAY: float = 1440.0

var day: int = 1
## Minutes since midnight, 0..1440.
var minutes: float = 8.0 * 60.0
var running: bool = false
var time_scale: float = 1.0

var _last_hour: int = 8


func _ready() -> void:
	SaveSystem.register("clock", self)


func _process(delta: float) -> void:
	if running:
		advance(delta * MINUTES_PER_DAY / REAL_SECONDS_PER_DAY * time_scale)


## Hour as a float, 0..24 (13.5 = 13:30).
func hour() -> float:
	return minutes / 60.0


func is_night() -> bool:
	return is_night_at(hour())


static func is_night_at(hour_value: float) -> bool:
	return hour_value < 5.75 or hour_value >= 18.5


func time_text() -> String:
	return "%02d:%02d" % [int(minutes) / 60, int(minutes) % 60]


func advance(game_minutes: float) -> void:
	minutes += game_minutes
	while minutes >= MINUTES_PER_DAY:
		minutes -= MINUTES_PER_DAY
		day += 1
		Events.day_changed.emit(day)
	_emit_hour()


func set_hour(value: float) -> void:
	minutes = fposmod(value, 24.0) * 60.0
	_emit_hour()


func _emit_hour() -> void:
	var now := int(hour())
	if now != _last_hour:
		_last_hour = now
		Events.hour_changed.emit(now)


func reset_state() -> void:
	day = 1
	set_hour(8.0)


func save_data() -> Dictionary:
	return {"day": day, "minutes": minutes}


func load_data(data: Dictionary) -> void:
	day = data.get("day", 1)
	set_hour(float(data.get("minutes", 480.0)) / 60.0)
