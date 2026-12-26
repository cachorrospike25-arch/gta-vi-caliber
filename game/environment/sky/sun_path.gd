class_name SunPath
extends RefCounted
## Where the sun, the moon and the stars are (pure functions).
## Ilhavera sits in the southern tropics: the sun rises over the east coast at
## about 5:45, crosses the northern sky and sets west at about 18:15, so the
## beach (which faces south) is front-lit all day and side-lit at dusk.

const LATITUDE: float = deg_to_rad(-35.0)
const DECLINATION: float = deg_to_rad(-5.3)
## The moon takes the southern sky: it rises out of the sea in front of the
## beach early in the evening.
const MOON_LATITUDE: float = deg_to_rad(-10.0)
const MOON_DECLINATION: float = deg_to_rad(-24.0)
## The moon needs this many game days for a full swing of its phase.
const MOON_CYCLE_DAYS: float = 9.0
## How far (hours) the moon drifts from "rises at sunset". Never leaves the
## night completely dark for long.
const MOON_DRIFT_HOURS: float = 1.8


## Unit vector from the ground toward the sun.
static func sun_direction(hour: float) -> Vector3:
	return _direction((hour - 12.0) / 24.0 * TAU, DECLINATION, LATITUDE)


## Unit vector from the ground toward the moon.
static func moon_direction(hour: float, day: int) -> Vector3:
	var angle := (hour - 24.0 - moon_offset(hour, day)) / 24.0 * TAU
	return _direction(angle, MOON_DECLINATION, MOON_LATITUDE)


## Hours the moon lags behind the point opposite the sun. Continuous across
## midnight: the day number and the hour advance together.
static func moon_offset(hour: float, day: int) -> float:
	return sin((float(day) + hour / 24.0) / MOON_CYCLE_DAYS * TAU) * MOON_DRIFT_HOURS


## Lit share of the disc, 0 new .. 1 full.
static func moon_phase(hour: float, day: int) -> float:
	var cosine := sun_direction(hour).dot(moon_direction(hour, day))
	return clampf(0.5 - 0.5 * cosine, 0.0, 1.0)


## Degrees above the horizon.
static func elevation(direction: Vector3) -> float:
	return rad_to_deg(asin(clampf(direction.y, -1.0, 1.0)))


## Rotation that carries star-map directions into the sky of this hour. Stars
## turn around the southern celestial pole, 35 degrees above the sea.
static func star_basis(hour: float, day: int) -> Basis:
	var pole := Vector3(0.0, sin(-LATITUDE), cos(-LATITUDE))
	var turn := (hour / 24.0 + float(day % 365) / 365.0) * TAU
	return Basis(pole, turn)


static func _direction(hour_angle: float, declination: float, latitude: float) -> Vector3:
	var up := sin(latitude) * sin(declination)
	up += cos(latitude) * cos(declination) * cos(hour_angle)
	var north := cos(latitude) * sin(declination)
	north -= sin(latitude) * cos(declination) * cos(hour_angle)
	var west := cos(declination) * sin(hour_angle)
	return Vector3(-west, up, -north).normalized()
