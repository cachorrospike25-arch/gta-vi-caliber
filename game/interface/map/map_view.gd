class_name MapView
extends Control
## Window onto the chart: draws a MapSheet through its own antialiased
## viewport at the exact pixel size on screen. Knows only position, zoom and
## rotation; whoever hosts it draws markers on top with world_to_view().

## World point (x, z) shown at `anchor`.
var center: Vector2 = Vector2.ZERO
## Interface units per metre.
var zoom: float = 1.0
## Map rotation in radians (minimap turns with the camera).
var angle: float = 0.0
## Where `center` sits inside the control, 0..1.
var anchor: Vector2 = Vector2(0.5, 0.5)
var sheet: MapSheet

var _viewport: SubViewport


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _ready() -> void:
	_viewport = SubViewport.new()
	_viewport.disable_3d = true
	_viewport.gui_disable_input = true
	_viewport.msaa_2d = Viewport.MSAA_4X
	_viewport.render_target_update_mode = SubViewport.UPDATE_WHEN_PARENT_VISIBLE
	_viewport.size = Vector2i(64, 64)
	add_child(_viewport)
	sheet = MapSheet.new()
	_viewport.add_child(sheet)
	resized.connect(refresh)
	refresh()


func _draw() -> void:
	draw_texture_rect(_viewport.get_texture(), Rect2(Vector2.ZERO, size), false)


## Applies center, zoom and angle. Call after changing any of them.
func refresh() -> void:
	if _viewport == null or size.x < 1.0 or size.y < 1.0:
		return
	var density := pixel_density()
	var wanted := Vector2i((size * density).ceil().clamp(Vector2(16, 16), Vector2(4096, 4096)))
	if _viewport.size != wanted:
		_viewport.size = wanted
		queue_redraw()
	_viewport.canvas_transform = Transform2D(0.0, density, 0.0, Vector2.ZERO) * world_transform()
	sheet.set_zoom(zoom * density.x)


## Physical pixels per interface unit where this control is drawn.
func pixel_density() -> Vector2:
	if not is_inside_tree():
		return Vector2.ONE
	var scaled := get_viewport().get_screen_transform() * get_global_transform_with_canvas()
	return scaled.get_scale().max(Vector2(0.25, 0.25))


## World metres -> this control's units.
func world_transform() -> Transform2D:
	return Transform2D(angle, Vector2(zoom, zoom), 0.0, size * anchor) * Transform2D(0.0, -center)


func world_to_view(point: Vector2) -> Vector2:
	return world_transform() * point


func view_to_world(point: Vector2) -> Vector2:
	return world_transform().affine_inverse() * point


## Skips rendering while a parent is only faded out.
func set_active(active: bool) -> void:
	if _viewport != null:
		_viewport.render_target_update_mode = (
			SubViewport.UPDATE_WHEN_PARENT_VISIBLE if active else SubViewport.UPDATE_DISABLED
		)
