class_name WaterSurface
extends RefCounted
## Height of sea and lake at any point and moment. The same waves are drawn
## by water.gdshader, so what floats sits exactly on what is seen.

const GRAVITY: float = 9.81
## Direction (degrees), length (m), height (m) on a day with Weather.sea = 1.
const WAVES: Array[Vector3] = [
	Vector3(205.0, 34.0, 0.17),
	Vector3(228.0, 21.0, 0.10),
	Vector3(186.0, 12.6, 0.062),
	Vector3(251.0, 7.9, 0.036),
	Vector3(164.0, 4.7, 0.019),
	Vector3(275.0, 3.1, 0.011),
]
const LAKE_CALM: float = 0.22

## Seconds of wave motion; advanced by Ocean while a session runs.
static var clock: float = 0.0
static var _trains: PackedVector4Array = PackedVector4Array()


## Direction * wave number (x, y), angular speed (z), height (w).
static func trains() -> PackedVector4Array:
	if _trains.is_empty():
		for wave in WAVES:
			var number := TAU / wave.y
			var way := Vector2.from_angle(deg_to_rad(wave.x)) * number
			_trains.append(Vector4(way.x, way.y, sqrt(GRAVITY * number), wave.z))
	return _trains


## Surface height in metres, or -INF where there is no water.
static func height_at(x: float, z: float, time: float = clock) -> float:
	var level := MapLayout.water_level_at(x, z)
	if level == -INF:
		return level
	return level + _swell(x, z, time) * strength(level)


static func normal_at(x: float, z: float, time: float = clock) -> Vector3:
	var level := MapLayout.water_level_at(x, z)
	if level == -INF:
		return Vector3.UP
	var slope := Vector2.ZERO
	for train in trains():
		var rate := cos(train.x * x + train.y * z - train.z * time) * train.w
		slope += Vector2(train.x, train.y) * rate
	slope *= strength(level)
	return Vector3(-slope.x, 1.0, -slope.y).normalized()


## Metres of water down to the ground; 0 on dry land.
static func depth_at(x: float, z: float) -> float:
	return maxf(height_at(x, z) - MapLayout.height_at(x, z), 0.0)


static func is_water(x: float, z: float) -> bool:
	return depth_at(x, z) > 0.0


## Wave height factor of the sea or of the sheltered lake.
static func strength(level: float) -> float:
	return Weather.sea * (LAKE_CALM if level > 1.0 else 1.0)


static func _swell(x: float, z: float, time: float) -> float:
	var height := 0.0
	for train in trains():
		height += sin(train.x * x + train.y * z - train.z * time) * train.w
	return height
