class_name HudMinimap
extends Control
## The small chart in the corner: turns with the camera, zooms out with
## speed, shows the route, marks and the name of the street district.

const BOX := Vector2(330.0, 226.0)
const WALK_ZOOM: float = 1.05
const FAST_ZOOM: float = 0.42
const FAST_KMH: float = 130.0
const REFRESH: float = 0.25

var _view: MapView
var _marks: MapMarks
var _overlay: MapOverlay
var _wait: float = 0.0
var _zoom: float = WALK_ZOOM


func _init(marks: MapMarks) -> void:
	_marks = marks
	custom_minimum_size = BOX
	size = BOX
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _ready() -> void:
	_view = MapView.new()
	_view.anchor = Vector2(0.5, 0.66)
	add_child(UiKit.full_rect(_view))
	_overlay = MapOverlay.new(_view, _marks)
	add_child(UiKit.full_rect(_overlay))
	var frame := Control.new()
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.draw.connect(_draw_frame.bind(frame))
	add_child(UiKit.full_rect(frame))


func _draw_frame(frame: Control) -> void:
	var rect := Rect2(Vector2.ZERO, size)
	frame.draw_rect(rect, Color(UiPalette.DEEP, 0.95), false, 5.0)
	ChartFrame.draw_border(frame, rect.grow(-3.0), 0.75)


func _process(delta: float) -> void:
	var player := Game.player
	if player == null or not is_visible_in_tree():
		return
	var here := player.global_position
	var speed := player.vehicle.speed_kmh() if player.vehicle != null else 0.0
	var wanted := lerpf(WALK_ZOOM, FAST_ZOOM, clampf(speed / FAST_KMH, 0.0, 1.0))
	wanted /= maxf(float(UiPrefs.read(&"minimap_range")), 0.25)
	_zoom = lerpf(_zoom, wanted, 1.0 - exp(-delta * 1.6))
	_view.center = Vector2(here.x, here.z)
	_view.zoom = _zoom
	_view.angle = player.camera.yaw if bool(UiPrefs.read(&"minimap_rotates")) else 0.0
	if player.vehicle != null and _view.angle != 0.0:
		var ahead := -player.vehicle.global_basis.z
		_view.angle = lerp_angle(player.camera.yaw, atan2(-ahead.x, -ahead.z), 1.0)
	_view.refresh()
	_overlay.queue_redraw()
	_wait -= delta
	if _wait <= 0.0:
		_wait = REFRESH
		_marks.follow(here, REFRESH)
		_view.sheet.set_route(_marks.route.line, UiPalette.marker(&"waypoint"))
