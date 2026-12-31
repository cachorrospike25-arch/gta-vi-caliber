class_name MissionPlace
extends RefCounted
## Turns the short place strings of mission data into world positions.
##
##   home_workshop          3 m in front of the door, facing the street
##   home_workshop:2,6      2 m to the right of the door, 6 m to the street
##   home_workshop:in       inside, behind the door
##   home_workshop:road     parked at the kerb in front of the door
##   1180,1720              ground at x, z
##   road:1180,1720         right-hand lane of the closest road
##   sea:-2650,2760         water surface
##   deep:-2650,2760        1.2 m above the sea floor
##   shore:-3590,720        shallow water nearby: a boat floats, a person wades
##   beach:-300,2200        dry sand at the waterline nearby
## A trailing "^90" sets the yaw in degrees (0 looks north, 90 west).

static var _cache: Dictionary = {}

var position: Vector3 = Vector3.ZERO
var yaw: float = 0.0
var valid: bool = false


## Same string, same place: results are shared, treat them as read-only.
static func resolve(text: String) -> MissionPlace:
	if _cache.has(text):
		return _cache[text]
	var place := MissionPlace.new()
	place._parse(text)
	if not place.valid:
		push_error("mission place does not exist: '%s'" % text)
	_cache[text] = place
	return place


static func at(position_value: Vector3, yaw_value: float = 0.0) -> MissionPlace:
	var place := MissionPlace.new()
	place.position = position_value
	place.yaw = yaw_value
	place.valid = true
	return place


static func exists(text: String) -> bool:
	var place := MissionPlace.new()
	place._parse(text)
	return place.valid


static func yaw_toward(from: Vector3, to: Vector3) -> float:
	return atan2(from.x - to.x, from.z - to.z)


static func ground(x: float, z: float) -> Vector3:
	return Vector3(x, MapLayout.height_at(x, z), z)


func _parse(text: String) -> void:
	var body := text
	if text.contains("^"):
		body = text.get_slice("^", 0)
	var head := body.get_slice(":", 0)
	var tail := body.get_slice(":", 1) if body.contains(":") else ""
	match head:
		"road":
			_on_road(_pair(tail))
		"sea":
			var at_sea := _pair(tail)
			_put(
				Vector3(at_sea.x, maxf(MapLayout.water_level_at(at_sea.x, at_sea.y), 0.0), at_sea.y)
			)
		"deep":
			var below := _pair(tail)
			_put(ground(below.x, below.y) + Vector3.UP * 1.2)
		"shore":
			_at_coast(_pair(tail), -13.0)
			position.y = MapLayout.SEA_LEVEL
		"beach":
			_at_coast(_pair(tail), 14.0)
		_:
			if PoiCatalog.get_poi(StringName(head)).is_empty():
				if head.contains(",") and head.get_slice(",", 0).is_valid_float():
					var point := _pair(head)
					_put(ground(point.x, point.y))
			else:
				_at_poi(PoiCatalog.get_poi(StringName(head)), tail)
	if valid and text.contains("^"):
		yaw = deg_to_rad(text.get_slice("^", 1).to_float())


func _put(position_value: Vector3) -> void:
	position = position_value
	valid = true


func _pair(text: String) -> Vector2:
	return Vector2(text.get_slice(",", 0).to_float(), text.get_slice(",", 1).to_float())


func _at_poi(poi: Dictionary, detail: String) -> void:
	var door: Vector3 = poi["pos"]
	var facing: Vector3 = poi["facing"]
	yaw = atan2(-facing.x, -facing.z)
	if detail == "road":
		_on_road(Vector2(door.x, door.z))
		return
	if detail == "in":
		_put(door - facing * 3.5)
		return
	var offset := Vector2(0.0, 3.0) if detail.is_empty() else _pair(detail)
	var right := facing.cross(Vector3.UP)
	var spot := door + right * offset.x + facing * offset.y
	if poi["kind"] == &"secret" or poi["kind"] == &"landmark" or poi["kind"] == &"farm":
		spot = ground(spot.x, spot.z)
	_put(spot)


## Walks along the slope of the coast until the wanted distance to the
## waterline (negative = in the water). Looks out to sea.
func _at_coast(point: Vector2, wanted: float) -> void:
	for _i in 60:
		var here := MapLayout.coast_distance(point.x, point.y)
		if absf(here - wanted) < 1.0:
			break
		point += _to_land(point) * clampf(wanted - here, -40.0, 40.0)
	_put(ground(point.x, point.y))
	var out := -_to_land(point)
	yaw = atan2(-out.x, -out.y)


static func _to_land(point: Vector2) -> Vector2:
	var dx := (
		MapLayout.coast_distance(point.x + 4.0, point.y)
		- MapLayout.coast_distance(point.x - 4.0, point.y)
	)
	var dz := (
		MapLayout.coast_distance(point.x, point.y + 4.0)
		- MapLayout.coast_distance(point.x, point.y - 4.0)
	)
	return Vector2(dx, dz).normalized()


## Kerb side of the closest road, on the side the point lies.
func _on_road(point: Vector2) -> void:
	var from := Vector3(point.x, 0.0, point.y)
	var edge := MapLayout.roads().nearest_edge(from)
	if edge == null:
		return
	var distance := clampf(edge.closest_distance(from), 9.0, maxf(edge.length - 9.0, 9.0))
	var centre := edge.sample(distance)
	var along := edge.direction(distance)
	var right := along.cross(Vector3.UP).normalized()
	var forward := right.dot(from - centre) >= 0.0
	if not forward:
		right = -right
		along = -along
	_put(centre + right * maxf(edge.width * 0.5 - 1.5, 1.2))
	yaw = atan2(-along.x, -along.z)
