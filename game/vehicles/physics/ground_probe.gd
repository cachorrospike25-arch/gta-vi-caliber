class_name GroundProbe
extends RefCounted
## What the wheels stand on, from the layout maths (no colliders involved).


static func kind_at(position: Vector3) -> StringName:
	if Game.world == null or _is_paved(position):
		return &"asphalt"
	if position.y < MapLayout.water_level_at(position.x, position.z) + 0.05:
		return &"water"
	var coast := MapLayout.coast_distance(position.x, position.z)
	if coast < 70.0 and position.y < 4.5:
		return &"sand"
	return &"rock" if MapLayout.normal_at(position.x, position.z).y < 0.8 else &"grass"


## Roads, streets, bridges and floors above the terrain.
static func _is_paved(position: Vector3) -> bool:
	if position.y > MapLayout.height_at(position.x, position.z) + 0.9:
		return true
	if MapLayout.roads().is_on_road(position.x, position.z, 0.6):
		return true
	return MapLayout.is_urban(position.x, position.z)
