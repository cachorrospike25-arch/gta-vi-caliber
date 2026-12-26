extends Node
## Weather state (autoload `Weather`): live values, the automatic schedule, the
## lightning and the global shader parameters. Rules live in WeatherModel.
## ids: &"clear", &"cloudy", &"fog", &"rain", &"storm"

## A bolt struck. `position` is where it is in the sky; thunder comes later.
signal lightning(position: Vector3)

const IDS: Array[StringName] = [&"clear", &"cloudy", &"fog", &"rain", &"storm"]
## Global shader parameters, created here so any shader can use them.
const SHADER_GLOBALS: Dictionary = {
	&"world_wetness": RenderingServer.GLOBAL_VAR_TYPE_FLOAT,
	&"world_rain": RenderingServer.GLOBAL_VAR_TYPE_FLOAT,
	&"world_night": RenderingServer.GLOBAL_VAR_TYPE_FLOAT,
	&"world_wind": RenderingServer.GLOBAL_VAR_TYPE_VEC3,
}
const PLAN_LENGTH: int = 4
## Trade wind: blows toward the north-west.
const WIND_YAW: float = deg_to_rad(215.0)
const BOLT_GAP := Vector2(4.0, 15.0)

var current: StringName = &"clear"
## 0..1 live values, smoothed by the module. Others only read them.
var rain: float = 0.0
var wetness: float = 0.0
var cloudiness: float = 0.3
var fog: float = 0.0
var wind: Vector3 = Vector3(2.0, 0.0, 1.0)
## Wave height factor (1 = ordinary day).
var sea: float = 0.75
## Brightness of the current lightning flash, 0..1.
var flash: float = 0.0
## Where the last bolt was, relative to nothing (world position).
var bolt_position: Vector3 = Vector3(0.0, 1200.0, 3000.0)
## False freezes the schedule; hold() is the usual way for missions.
var automatic: bool = true

var _model := WeatherModel.new()
var _rng := RandomNumberGenerator.new()
## Next changes: {"id": StringName, "at": absolute game minutes}.
var _plan: Array[Dictionary] = []
var _gust_time: float = 0.0
var _bolt_timer: float = 6.0
var _flash_age: float = 10.0
var _sent: Dictionary = {}


func _init() -> void:
	for key: StringName in SHADER_GLOBALS:
		if ProjectSettings.has_setting("shader_globals/%s" % key):
			continue
		var is_vector: bool = SHADER_GLOBALS[key] == RenderingServer.GLOBAL_VAR_TYPE_VEC3
		var value: Variant = Vector3.ZERO if is_vector else 0.0
		RenderingServer.global_shader_parameter_add(key, SHADER_GLOBALS[key], value)


func _ready() -> void:
	_rng.randomize()
	SaveSystem.register("weather", self)
	_model.snap_to(current)
	_publish()
	add_child(GraphicsApplier.new())


func _process(delta: float) -> void:
	if Clock.running and automatic:
		_follow_plan()
	var sunshine := (1.0 - cloudiness) * (0.0 if Clock.is_night() else 1.0)
	_model.advance(current, delta, sunshine)
	_gust_time += delta
	_update_lightning(delta)
	_publish()


func set_weather(id: StringName, instant: bool = false) -> void:
	if id not in IDS:
		return
	_apply(id, instant)
	_make_plan()


## Fixes the weather for some game hours (missions), then the schedule goes on.
func hold(id: StringName, hours: float) -> void:
	if id not in IDS:
		return
	_apply(id, false)
	_plan = [{"id": WeatherModel.pick_next(id, Clock.hour(), _rng.randf()), "at": 0.0}]
	_plan[0]["at"] = _now() + hours * 60.0
	_extend_plan()


## Portuguese name of a state (default: the current one).
func display_name(id: StringName = &"") -> String:
	return WeatherModel.display_name(current if id.is_empty() else id)


## Next changes for the phone and the radio: [{"id", "name", "hour"}].
func forecast() -> Array[Dictionary]:
	if _plan.is_empty():
		_make_plan()
	var result: Array[Dictionary] = []
	for step in _plan:
		var hour := fposmod(float(step["at"]) / 60.0, 24.0)
		result.append({"id": step["id"], "name": display_name(step["id"]), "hour": hour})
	return result


func reset_state() -> void:
	automatic = true
	set_weather(&"clear", true)
	_model.wetness = 0.0
	_publish()


func save_data() -> Dictionary:
	return {"current": current, "values": _model.to_dict(), "plan": _plan}


func load_data(data: Dictionary) -> void:
	set_weather(data.get("current", &"clear"), true)
	_model.from_dict(data.get("values", {}))
	var plan: Array = data.get("plan", [])
	if not plan.is_empty():
		_plan.assign(plan)
	_publish()


func _apply(id: StringName, instant: bool) -> void:
	var changed := id != current
	current = id
	if instant:
		_model.snap_to(id)
		_publish()
	if changed:
		Events.weather_changed.emit(id)


func _now() -> float:
	return float(Clock.day - 1) * Clock.MINUTES_PER_DAY + Clock.minutes


func _follow_plan() -> void:
	var now := _now()
	if _plan.is_empty() or float(_plan[0]["at"]) > now + 2.0 * Clock.MINUTES_PER_DAY:
		_make_plan()
	while float(_plan[0]["at"]) <= now:
		var step: Dictionary = _plan.pop_front()
		# After sleeping, the weather that came meanwhile is already here.
		_apply(step["id"], now - float(step["at"]) > 30.0)
		_extend_plan()


func _make_plan() -> void:
	var stay := WeatherModel.pick_duration(current, _rng.randf()) * 60.0
	var at := _now() + stay
	var hour := fposmod(at / 60.0, 24.0)
	_plan = [{"id": WeatherModel.pick_next(current, hour, _rng.randf()), "at": at}]
	_extend_plan()


func _extend_plan() -> void:
	while _plan.size() < PLAN_LENGTH:
		var last: Dictionary = (
			_plan.back() if not _plan.is_empty() else {"id": current, "at": _now()}
		)
		var stay := WeatherModel.pick_duration(last["id"], _rng.randf()) * 60.0
		var at := float(last["at"]) + stay
		var hour := fposmod(at / 60.0, 24.0)
		_plan.append({"id": WeatherModel.pick_next(last["id"], hour, _rng.randf()), "at": at})


func _update_lightning(delta: float) -> void:
	_flash_age += delta
	flash = flash_curve(_flash_age)
	if current != &"storm" or rain < 0.55:
		return
	_bolt_timer -= delta
	if _bolt_timer > 0.0:
		return
	_bolt_timer = _rng.randf_range(BOLT_GAP.x, BOLT_GAP.y)
	var center := Vector3.ZERO
	var camera := get_viewport().get_camera_3d() if is_inside_tree() else null
	if camera != null:
		center = camera.global_position
	var angle := _rng.randf() * TAU
	var reach := lerpf(500.0, 4200.0, sqrt(_rng.randf()))
	bolt_position = Vector3(center.x + cos(angle) * reach, 1100.0, center.z + sin(angle) * reach)
	_flash_age = 0.0
	lightning.emit(bolt_position)


## Two return strokes and an afterglow: 0..1 by seconds since the bolt.
static func flash_curve(age: float) -> float:
	if age > 1.0:
		return 0.0
	var first := exp(-age * 16.0)
	var second := exp(-maxf(age - 0.14, 0.0) * 9.0) * 0.8 if age >= 0.14 else 0.0
	return clampf(maxf(first, second) - age * 0.02, 0.0, 1.0)


func _publish() -> void:
	rain = _model.rain
	wetness = _model.wetness
	cloudiness = _model.clouds
	fog = _model.fog
	sea = _model.sea
	var gust := sin(_gust_time * 0.37) * 0.5 + sin(_gust_time * 0.93 + 1.7) * 0.3
	gust += sin(_gust_time * 2.1 + 0.4) * 0.2
	var yaw := WIND_YAW + sin(_gust_time * 0.021) * 0.5
	wind = Vector3(sin(yaw), 0.0, cos(yaw)) * _model.wind_speed * (1.0 + gust * 0.35)
	_send(&"world_wetness", wetness)
	_send(&"world_rain", rain)
	_send(&"world_night", LightModel.night_at(Clock.hour()))
	if not wind.is_equal_approx(_sent.get(&"world_wind", Vector3.INF)):
		_sent[&"world_wind"] = wind
		RenderingServer.global_shader_parameter_set(&"world_wind", wind)


func _send(key: StringName, value: float) -> void:
	if absf(value - float(_sent.get(key, -1.0))) > 0.0005:
		_sent[key] = value
		RenderingServer.global_shader_parameter_set(key, value)
