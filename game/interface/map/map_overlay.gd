class_name MapOverlay
extends Control
## Symbols over a MapView: places, markers, waypoint, police search area and
## the player. Used by the minimap (marks stick to the edge) and the page.

const ICON_SIDE: float = 26.0
## Kinds of place worth a symbol; the minimap leaves the landmarks out.
const PLACE_KINDS: Array[StringName] = [
	&"safehouse",
	&"garage",
	&"dealership",
	&"custom_shop",
	&"clothing",
	&"gear",
	&"barber",
	&"convenience",
	&"restaurant",
	&"bank",
	&"hospital",
	&"police",
	&"fuel",
	&"market",
	&"electronics",
	&"bar",
	&"club",
	&"airport",
	&"stadium",
	&"mall",
	&"landmark",
]

var view: MapView
var marks: MapMarks
var sticks_to_edge: bool = true
var hidden_kinds: Dictionary = {}
## Place under the pointer, drawn larger.
var highlighted: StringName = &""


func _init(on_view: MapView, shared: MapMarks) -> void:
	view = on_view
	marks = shared
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true


func _draw() -> void:
	_draw_search_area()
	_draw_places()
	for id: StringName in marks.markers:
		var mark: Dictionary = marks.markers[id]
		_draw_marker(id, mark["position"], mark["color"])
	if marks.has_waypoint:
		var at := _place(marks.waypoint, true)
		_icon(&"waypoint", at, UiPalette.marker(&"waypoint"), ICON_SIDE + 6.0)
	_draw_player()


func _draw_places() -> void:
	var bounds := Rect2(Vector2.ZERO, size).grow(ICON_SIDE)
	for poi in PoiCatalog.all():
		if poi["secret"] or poi["kind"] not in PLACE_KINDS or hidden_kinds.has(poi["kind"]):
			continue
		var pos: Vector3 = poi["pos"]
		var at := view.world_to_view(Vector2(pos.x, pos.z))
		if not bounds.has_point(at):
			continue
		var is_mine: bool = poi["kind"] == &"safehouse" and Economy.owns(poi["id"])
		var tint := UiPalette.TEAL_BRIGHT if is_mine else UiPalette.IVORY
		var side := ICON_SIDE * (1.5 if poi["id"] == highlighted else 1.0)
		draw_circle(at, side * 0.62, Color(UiPalette.DEEP, 0.85), true, -1.0, true)
		_icon(poi["kind"], at, tint, side * 0.8)


func _draw_marker(id: StringName, position: Vector3, color: Color) -> void:
	var at := _place(position, sticks_to_edge)
	var kind := String(id)
	var icon: StringName = &"target"
	if kind.begins_with("start_"):
		icon = &"mission"
	elif kind.begins_with("person"):
		icon = &"person"
	elif kind.begins_with("vehicle"):
		icon = &"car"
	draw_circle(at, ICON_SIDE * 0.66, Color(UiPalette.DEEP, 0.9), true, -1.0, true)
	draw_arc(at, ICON_SIDE * 0.66, 0.0, TAU, 28, color, 2.0, true)
	_icon(icon, at, color, ICON_SIDE * 0.86)


func _draw_search_area() -> void:
	if Police.level <= 0:
		return
	var area: Dictionary = Police.search_area()
	var center: Vector3 = area["center"]
	var at := view.world_to_view(Vector2(center.x, center.z))
	var tint := UiPalette.marker(&"police")
	var radius := float(area["radius"]) * view.zoom
	draw_circle(at, radius, Color(tint, 0.16), true, -1.0, true)
	draw_arc(at, radius, 0.0, TAU, 64, Color(tint, 0.8), 2.0, true)


func _draw_player() -> void:
	if Game.player == null:
		return
	var here := Game.player.global_position
	var at := view.world_to_view(Vector2(here.x, here.z))
	var yaw := Game.player.facing
	if Game.player.vehicle != null:
		var ahead := -Game.player.vehicle.global_basis.z
		yaw = atan2(-ahead.x, -ahead.z)
	var turn := Transform2D(view.angle - yaw, at)
	var shape := PackedVector2Array(
		[Vector2(0, -14), Vector2(10, 11), Vector2(0, 5), Vector2(-10, 11)]
	)
	var outline := turn * shape
	draw_colored_polygon(outline, UiPalette.IVORY)
	outline.append(outline[0])
	draw_polyline(outline, UiPalette.DEEP, 2.0, true)


func _place(position: Vector3, sticks: bool) -> Vector2:
	var at := view.world_to_view(Vector2(position.x, position.z))
	if not sticks:
		return at
	var room := Rect2(Vector2.ZERO, size).grow(-ICON_SIDE * 0.75)
	if room.has_point(at):
		return at
	var middle := size * view.anchor
	var way := at - middle
	var share := 1.0
	for axis in 2:
		if way[axis] > 0.001:
			share = minf(share, (room.end[axis] - middle[axis]) / way[axis])
		elif way[axis] < -0.001:
			share = minf(share, (room.position[axis] - middle[axis]) / way[axis])
	return middle + way * maxf(share, 0.0)


func _icon(id: StringName, at: Vector2, tint: Color, side: float) -> void:
	var box := Rect2(at - Vector2(side, side) * 0.5, Vector2(side, side))
	draw_texture_rect(UiIcons.texture(id), box, false, tint)
