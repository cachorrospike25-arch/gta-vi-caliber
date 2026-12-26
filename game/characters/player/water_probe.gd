class_name WaterProbe
extends RefCounted
## Where the water surface is. Uses the wave-accurate WaterSurface class of
## the Environment module when the build has it, else the calm level of
## MapLayout. All swimming code asks here.


## Water height at a point, or -INF when there is no water.
static func level_at(position: Vector3) -> float:
	var level := MapLayout.water_level_at(position.x, position.z)
	if level == -INF:
		return level
	return OptionalApi.water_height(position, level)


## Metres of water above `position`; negative or -INF when it is dry.
static func depth_at(position: Vector3) -> float:
	var level := level_at(position)
	return -INF if level == -INF else level - position.y
