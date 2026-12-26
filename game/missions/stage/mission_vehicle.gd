class_name MissionVehicle
extends MissionActor
## A story vehicle. Data keys: car (spec id or category), at/pos, color
## (html), tough (health multiplier), water (true for boats).
## Orders: drive() along roads, sail() over water, halt().

const ARRIVE_RADIUS: float = 9.0
const STUCK_SECONDS: float = 7.0
## Tried in order when the catalogue has no model of the wanted category.
const STAND_INS: Dictionary = {
	&"pickup": [&"truck", &"suv", &"sedan"],
	&"truck": [&"van", &"pickup", &"sedan"],
	&"van": [&"service", &"truck", &"suv", &"sedan"],
	&"service": [&"pickup", &"truck", &"van", &"sedan"],
	&"sport": [&"super", &"compact", &"sedan"],
	&"super": [&"sport", &"luxury", &"sedan"],
	&"luxury": [&"sedan"],
	&"suv": [&"pickup", &"sedan"],
	&"classic": [&"sedan", &"compact"],
	&"moto_urban": [&"moto_sport", &"compact"],
	&"moto_sport": [&"moto_urban", &"sport", &"compact"],
	&"bus": [&"van", &"truck", &"sedan"],
	&"police": [&"sedan"],
	&"boat": [&"compact"],
}

var speed: float = 12.0
var pace: StringName = &"calm"
## Used while no node exists.
var far_health: float = 100.0
var moving: bool = false

var _stops: Array[Vector3] = []
var _line: PackedVector3Array = PackedVector3Array()
var _cursor: float = 0.0
var _pilot: Node = null
var _own_pilot: MissionAutopilot = null
var _on_road: bool = true
var _still: float = 0.0
var _scan: float = 0.0


static func pick_spec(wanted: StringName, variant: int = 0) -> StringName:
	if VehicleCatalog.get_spec(wanted) != null:
		return wanted
	var order: Array = [wanted]
	order.append_array(STAND_INS.get(wanted, [&"sedan", &"compact"]))
	for category: StringName in order:
		var found := VehicleCatalog.of_category(category)
		if not found.is_empty():
			return found[absi(variant) % found.size()].id
	return VehicleCatalog.all()[0].id


func car() -> Vehicle:
	return node as Vehicle


func health() -> float:
	return car().health if is_live() else far_health


func is_wrecked() -> bool:
	return down or health() <= 0.0


func is_water() -> bool:
	return data.get("water", false)


func has_arrived() -> bool:
	return not moving


## Rough share of the current trip already done, 0..1.
func progress() -> float:
	return clampf(_cursor / maxf(_line.size() - 1.0, 1.0), 0.0, 1.0)


# --- orders --------------------------------------------------------------------


## Follows the roads through every stop. style: &"calm", &"fast", &"chase".
func drive(stops: Array[Vector3], style: StringName = &"calm", pace_speed: float = 12.0) -> void:
	var line_stops: Array[Vector3] = [position]
	line_stops.append_array(stops)
	_begin(stops, MissionRoute.through(line_stops), style, pace_speed)
	_on_road = true


## Straight legs: boats, race lines, open ground.
func sail(stops: Array[Vector3], style: StringName = &"calm", pace_speed: float = 12.0) -> void:
	var line_stops: Array[Vector3] = [position]
	line_stops.append_array(stops)
	_begin(stops, MissionRoute.straight(line_stops), style, pace_speed)
	_on_road = false


func halt() -> void:
	moving = false
	_stops.clear()
	_drop_pilot()
	if is_live() and not MissionHero.rides(self):
		car().set_controls(0.0, 0.0, 1.0, 1.0)


func destination() -> Vector3:
	return _stops[-1] if not _stops.is_empty() else position


func _begin(
	stops: Array[Vector3], line: PackedVector3Array, style: StringName, pace_speed: float
) -> void:
	_drop_pilot()
	_stops = stops.duplicate()
	_line = line
	_cursor = 0.0
	pace = style
	speed = pace_speed
	_still = 0.0
	moving = not _stops.is_empty()
	if is_live() and moving:
		_hire_pilot()


# --- node ----------------------------------------------------------------------


func _create_node() -> Node3D:
	if Game.traffic == null:
		return null
	var custom := {}
	if data.has("color"):
		custom["color"] = Color.html(data["color"])
	var spec := pick_spec(data.get("car", &"sedan"), int(data.get("variant", hash(id) % 97)))
	Game.traffic.clear_area(position, 7.0)
	var spawned := Game.traffic.spawn_persistent(spec, position, yaw, custom)
	if spawned == null:
		return null
	if data.has("tough"):
		spawned.max_health *= float(data["tough"])
	spawned.health = minf(spawned.max_health, spawned.max_health * far_health / 100.0)
	node = spawned
	if moving:
		_line = _remaining_line()
		_cursor = 0.0
		_hire_pilot()
	return spawned


func _before_free() -> void:
	far_health = car().health / maxf(car().max_health, 1.0) * 100.0
	_drop_pilot()


func _may_hide() -> bool:
	return not MissionHero.rides(self)


## The module that owns traffic drives on roads; everything else uses the
## mission autopilot.
func _hire_pilot() -> void:
	_still = 0.0
	if _on_road and Game.traffic != null and not _stops.is_empty():
		_pilot = Game.traffic.drive_to(car(), _stops[0], pace)
	if _pilot == null:
		_own_pilot = MissionAutopilot.attach(car(), _line, _cursor, speed)
		_own_pilot.on_water = is_water()


func _drop_pilot() -> void:
	if is_instance_valid(_own_pilot):
		_own_pilot.release()
	if is_instance_valid(_pilot):
		if _pilot.has_method("stop"):
			_pilot.call("stop")
		else:
			_pilot.queue_free()
	_own_pilot = null
	_pilot = null


func _live_tick(delta: float) -> void:
	yaw = node.rotation.y
	if car().health <= 0.0 and not down:
		down = true
		halt()
		stage.actor_downed.emit(self)
	if not moving:
		return
	_scan -= delta
	if _scan <= 0.0:
		_scan = 0.25
		_cursor = maxf(_cursor, MissionRoute.closest_cursor(_line, position))
	_check_stop()
	_watch_progress(delta)


func _far_tick(delta: float) -> void:
	if not moving:
		return
	var step := MissionRoute.advance(_line, _cursor, speed * delta)
	position = step[0]
	_cursor = step[1]
	var heading: Vector3 = step[2]
	yaw = atan2(-heading.x, -heading.z)
	if _cursor >= _line.size() - 1.001:
		_stops.clear()
		moving = false
	else:
		_check_stop()


func _check_stop() -> void:
	if _stops.is_empty():
		return
	var gap := _stops[0] - position
	if Vector2(gap.x, gap.z).length() > ARRIVE_RADIUS:
		return
	_stops.pop_front()
	if _stops.is_empty():
		halt()
	elif is_live() and _pilot != null:
		_drop_pilot()
		_hire_pilot()


## A driver that cannot get anywhere is replaced by the autopilot; the trip
## always goes on.
func _watch_progress(delta: float) -> void:
	if car().linear_velocity.length() > 1.0 or _own_pilot != null:
		_still = 0.0
		return
	_still += delta
	if _still > STUCK_SECONDS:
		_drop_pilot()
		_line = _remaining_line()
		_cursor = 0.0
		_own_pilot = MissionAutopilot.attach(car(), _line, 0.0, speed)
		_own_pilot.on_water = is_water()
		_still = 0.0


func _remaining_line() -> PackedVector3Array:
	var rest := PackedVector3Array([position])
	rest.append_array(_line.slice(int(_cursor) + 1))
	return rest if rest.size() > 1 else PackedVector3Array([position, destination()])


func to_save() -> Dictionary:
	var saved := super()
	saved["health"] = (
		car().health / maxf(car().max_health, 1.0) * 100.0 if is_live() else far_health
	)
	saved["stops"] = _stops.duplicate()
	saved["pace"] = pace
	saved["speed"] = speed
	saved["on_road"] = _on_road
	return saved


func from_save(saved: Dictionary) -> void:
	super(saved)
	far_health = maxf(saved.get("health", 100.0), 40.0)
	down = false
	var stops: Array[Vector3] = []
	stops.assign(saved.get("stops", []))
	if stops.is_empty():
		return
	if saved.get("on_road", true):
		drive(stops, saved["pace"], saved["speed"])
	else:
		sail(stops, saved["pace"], saved["speed"])
