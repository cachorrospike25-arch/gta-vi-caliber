class_name Tyre
extends RefCounted
## Tyre and ground maths: how much of the load becomes grip, and how it is
## shared between turning, driving and braking. Pure functions.

## kind -> grip dry, grip wet, rolling drag (share of load), looseness 0..1
const GROUNDS: Dictionary = {
	&"asphalt": [1.0, 0.80, 0.0, 0.0],
	&"dirt": [0.72, 0.58, 0.035, 0.6],
	&"grass": [0.64, 0.48, 0.055, 0.7],
	&"sand": [0.52, 0.58, 0.11, 1.0],
	&"rock": [0.86, 0.66, 0.01, 0.2],
	&"water": [0.45, 0.45, 0.22, 0.8],
}
## tyre id -> asphalt, wet asphalt, loose ground multipliers
const COMPOUNDS: Dictionary = {
	&"tyre_comfort": [1.0, 1.0, 1.0],
	&"tyre_sport": [1.07, 0.94, 0.80],
	&"tyre_offroad": [0.93, 1.0, 1.32],
	&"tyre_truck": [0.96, 1.0, 1.0],
	&"tyre_classic": [0.95, 0.93, 1.0],
	&"tyre_moto": [1.0, 0.96, 0.82],
	&"tyre_scooter": [0.96, 0.98, 0.9],
}


static func ground_grip(kind: StringName, wetness: float, compound: StringName) -> float:
	var ground: Array = GROUNDS.get(kind, GROUNDS[&"asphalt"])
	var rubber: Array = COMPOUNDS.get(compound, COMPOUNDS[&"tyre_comfort"])
	var base := lerpf(ground[0], ground[1], clampf(wetness, 0.0, 1.0))
	var firm := lerpf(rubber[0], rubber[1], clampf(wetness, 0.0, 1.0))
	return base * lerpf(firm, rubber[2], ground[3])


static func rolling_drag(kind: StringName, compound: StringName) -> float:
	var ground: Array = GROUNDS.get(kind, GROUNDS[&"asphalt"])
	return ground[2] * (0.55 if compound == &"tyre_offroad" else 1.0)


## Share of the grip used at a slip angle (radians). Rises to 1 at `peak`,
## then falls off gently so slides stay catchable.
static func side_curve(slip: float, peak: float, slide: float = 0.82) -> float:
	var x := absf(slip) / peak
	if x < 1.0:
		return x * (1.5 - 0.5 * x * x)
	return lerpf(1.0, slide, smoothstep(1.0, 4.5, x))


## Heavier loaded tyres give a little less grip per newton.
static func load_factor(load: float, static_load: float) -> float:
	return clampf(1.0 - 0.09 * (load / maxf(static_load, 1.0) - 1.0), 0.75, 1.1)


## Scales the wanted forces (x along, y across) into the friction circle.
static func share_grip(wanted: Vector2, limit: float) -> Vector2:
	var size := wanted.length()
	return wanted if size <= limit else wanted * (limit / size)


## Largest useful steering angle at a speed: enough for the tyre's peak, not
## more, so full lock on a keyboard never just ploughs straight on.
static func steer_limit(
	speed: float, max_steer: float, wheelbase: float, grip: float, peak: float
) -> float:
	if speed < 4.0:
		return max_steer
	var turn := atan(wheelbase * grip * 9.81 * 1.05 / (speed * speed))
	return minf(max_steer, turn + peak * lerpf(1.15, 0.45, clampf(speed / 55.0, 0.0, 1.0)))
