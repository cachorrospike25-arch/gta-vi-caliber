class_name WeatherModel
extends RefCounted
## Weather rules without nodes: what each state looks like, how fast values
## move toward it, and which state follows which (Markov chain by hour).

const IDS: Array[StringName] = [&"clear", &"cloudy", &"fog", &"rain", &"storm"]
const NAMES: Dictionary = {
	&"clear": "Céu limpo",
	&"cloudy": "Nublado",
	&"fog": "Neblina",
	&"rain": "Chuva",
	&"storm": "Tempestade",
}
## Steady values of each state. wind in m/s, sea = wave height factor.
const TARGETS: Dictionary = {
	&"clear": {"clouds": 0.3, "rain": 0.0, "fog": 0.0, "wind": 2.6, "sea": 0.75},
	&"cloudy": {"clouds": 0.78, "rain": 0.0, "fog": 0.0, "wind": 4.5, "sea": 1.0},
	&"fog": {"clouds": 0.62, "rain": 0.0, "fog": 1.0, "wind": 0.8, "sea": 0.45},
	&"rain": {"clouds": 0.95, "rain": 0.6, "fog": 0.08, "wind": 6.0, "sea": 1.25},
	&"storm": {"clouds": 1.0, "rain": 1.0, "fog": 0.14, "wind": 13.0, "sea": 2.1},
}
## Full-range travel time in real seconds.
const CLOUD_SECONDS: float = 55.0
const RAIN_SECONDS: float = 26.0
const FOG_SECONDS: float = 60.0
const WIND_SECONDS: float = 35.0
const SOAK_SECONDS: float = 45.0
const DRY_SECONDS: float = 210.0
## Rain only starts to fall once the sky has closed this much.
const RAIN_CLOUDS: float = 0.72
## Game hours a state lasts: shortest, longest.
const DURATION: Dictionary = {
	&"clear": Vector2(4.0, 11.0),
	&"cloudy": Vector2(2.0, 5.0),
	&"fog": Vector2(1.5, 3.5),
	&"rain": Vector2(1.5, 4.0),
	&"storm": Vector2(1.0, 2.5),
}
## Base weights of the next state. Fog and storms depend on the hour too.
const NEXT: Dictionary = {
	&"clear": {&"cloudy": 1.0, &"clear": 0.7, &"fog": 0.25},
	&"cloudy": {&"clear": 1.1, &"rain": 0.8, &"storm": 0.25, &"fog": 0.12},
	&"fog": {&"clear": 1.0, &"cloudy": 0.6},
	&"rain": {&"cloudy": 0.9, &"clear": 0.6, &"storm": 0.35, &"fog": 0.15},
	&"storm": {&"rain": 1.0, &"cloudy": 0.6, &"clear": 0.25},
}

var clouds: float = 0.3
var rain: float = 0.0
var fog: float = 0.0
var wetness: float = 0.0
var wind_speed: float = 2.6
var sea: float = 0.75


static func display_name(id: StringName) -> String:
	return NAMES.get(id, "")


## Relative chance of each following state when `id` ends at `hour`.
static func next_weights(id: StringName, hour: float) -> Dictionary:
	var weights: Dictionary = (NEXT[id] as Dictionary).duplicate()
	if weights.has(&"fog"):
		# Mist belongs to the end of the night.
		var dawn := smoothstep(1.0, 4.5, hour) * (1.0 - smoothstep(7.0, 9.0, hour))
		weights[&"fog"] *= dawn * 5.0
	if weights.has(&"storm"):
		# Tropical storms build up in the afternoon heat.
		var heat := smoothstep(12.0, 15.0, hour) * (1.0 - smoothstep(19.0, 22.0, hour))
		weights[&"storm"] *= 0.4 + heat * 2.4
	return weights


## Draws the next state. `roll` is 0..1.
static func pick_next(id: StringName, hour: float, roll: float) -> StringName:
	var weights := next_weights(id, hour)
	var total := 0.0
	for key: StringName in weights:
		total += weights[key]
	var left := roll * total
	for key: StringName in weights:
		left -= weights[key]
		if left <= 0.0:
			return key
	return weights.keys().back()


static func pick_duration(id: StringName, roll: float) -> float:
	var span: Vector2 = DURATION[id]
	return lerpf(span.x, span.y, roll)


## Jumps straight to the steady values of a state.
func snap_to(id: StringName) -> void:
	var target: Dictionary = TARGETS[id]
	clouds = target["clouds"]
	rain = target["rain"]
	fog = target["fog"]
	wind_speed = target["wind"]
	sea = target["sea"]
	wetness = 1.0 if rain > 0.3 else 0.0


## Moves every value toward the state. `sunshine` 0..1 speeds up drying.
func advance(id: StringName, delta: float, sunshine: float) -> void:
	var target: Dictionary = TARGETS[id]
	clouds = move_toward(clouds, target["clouds"], delta / CLOUD_SECONDS)
	var rain_target: float = target["rain"]
	if clouds < RAIN_CLOUDS:
		rain_target = 0.0
	rain = move_toward(rain, rain_target, delta / RAIN_SECONDS)
	# Clouds do not open while it still pours.
	if rain > 0.05:
		clouds = maxf(clouds, RAIN_CLOUDS)
	fog = move_toward(fog, target["fog"], delta / FOG_SECONDS)
	wind_speed = move_toward(wind_speed, target["wind"], delta * 13.0 / WIND_SECONDS)
	sea = move_toward(sea, target["sea"], delta * 1.6 / 90.0)
	if rain > 0.02:
		wetness = move_toward(wetness, 1.0, delta / SOAK_SECONDS * (0.35 + rain))
	else:
		wetness = move_toward(wetness, 0.0, delta / DRY_SECONDS * (0.5 + sunshine))


func to_dict() -> Dictionary:
	return {
		"clouds": clouds,
		"rain": rain,
		"fog": fog,
		"wetness": wetness,
		"wind": wind_speed,
		"sea": sea,
	}


func from_dict(data: Dictionary) -> void:
	clouds = data.get("clouds", clouds)
	rain = data.get("rain", rain)
	fog = data.get("fog", fog)
	wetness = data.get("wetness", wetness)
	wind_speed = data.get("wind", wind_speed)
	sea = data.get("sea", sea)
