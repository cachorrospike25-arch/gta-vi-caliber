class_name MapMarks
extends RefCounted
## What both maps show on top of the chart: mission markers, the player's
## waypoint and the GPS route to the most important of them.

signal changed

const REROUTE_SECONDS: float = 2.0
const ARRIVED: float = 18.0

## id -> {"position": Vector3, "label": String, "color": Color}
var markers: Dictionary = {}
var has_waypoint: bool = false
var waypoint: Vector3 = Vector3.ZERO
var route: GpsRoute = GpsRoute.new()

var _wait: float = 0.0
var _routed_to: Vector3 = Vector3.INF


func _init() -> void:
	Events.marker_added.connect(_on_marker_added)
	Events.marker_removed.connect(_on_marker_removed)


func reset() -> void:
	markers.clear()
	has_waypoint = false
	route.clear()
	_routed_to = Vector3.INF
	changed.emit()


func set_waypoint(position: Vector3) -> void:
	waypoint = position
	has_waypoint = true
	_wait = 0.0
	Events.waypoint_changed.emit(true, position)
	changed.emit()


func clear_waypoint() -> void:
	if not has_waypoint:
		return
	has_waypoint = false
	_wait = 0.0
	Events.waypoint_changed.emit(false, waypoint)
	changed.emit()


## Where the route leads: the waypoint, else the active mission's marker.
func goal() -> Vector3:
	if has_waypoint:
		return waypoint
	for id: StringName in markers:
		if String(id).begins_with("step_"):
			return markers[id]["position"]
	return Vector3.INF


## Keeps the route under the traveller; call a few times per second.
func follow(position: Vector3, delta: float) -> void:
	var target := goal()
	if (
		has_waypoint
		and Vector2(position.x - waypoint.x, position.z - waypoint.z).length() < ARRIVED
	):
		clear_waypoint()
		return
	if target == Vector3.INF:
		if not route.is_empty():
			route.clear()
			_routed_to = Vector3.INF
			changed.emit()
		return
	_wait -= delta
	var is_on_route := route.advance(position)
	if (_routed_to.distance_to(target) > 25.0 or not is_on_route) and _wait <= 0.0:
		_wait = REROUTE_SECONDS
		_routed_to = target
		route.compute(MapLayout.roads(), position, target)
	changed.emit()


func _on_marker_added(id: StringName, at: Vector3, label: String, color: Color) -> void:
	markers[id] = {"position": at, "label": label, "color": color}
	changed.emit()


func _on_marker_removed(id: StringName) -> void:
	markers.erase(id)
	changed.emit()
