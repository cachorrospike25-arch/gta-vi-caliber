class_name MapScreen
extends UiScreen
## The whole island: pan, zoom, read about places, set the GPS.

const MIN_ZOOM: float = 0.1
const MAX_ZOOM: float = 2.4
const PAN_SPEED: float = 900.0
const PICK_RADIUS: float = 30.0

var _view: MapView
var _overlay: MapOverlay
var _title: Label
var _detail: Label
var _is_dragging: bool = false
var _pointer: Vector2 = Vector2.INF


func _init() -> void:
	toggle_action = &"map"
	backdrop = &"dim"
	wants_focus = false


func build() -> void:
	_view = MapView.new()
	add_child(UiKit.full_rect(_view))
	var here := Game.player.global_position
	_view.center = Vector2(here.x, here.z)
	_view.zoom = 0.5
	var marks := InterfaceRoot.current().marks
	_overlay = MapOverlay.new(_view, marks)
	_overlay.sticks_to_edge = false
	add_child(UiKit.full_rect(_overlay))
	var frame := ChartFrame.new()
	frame.fill_alpha = 0.0
	frame.grid_alpha = 0.0
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(UiKit.full_rect(frame))
	_title = UiKit.label("Ilhavera", &"ScreenTitle")
	_detail = UiKit.text("", &"Body", 460.0)
	var card := UiKit.panel(&"Sheet", UiKit.vbox(2, [_title, _detail]))
	card.position = Vector2(56, 56)
	add_child(card)
	_footer = HintBar.new()
	var strip := UiKit.panel(&"Strip", _footer)
	strip.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	strip.grow_vertical = Control.GROW_DIRECTION_BEGIN
	strip.offset_left = 56.0
	strip.offset_bottom = -48.0
	add_child(strip)
	refresh_hints()
	_view.sheet.set_route(marks.route.line, UiPalette.marker(&"waypoint"))
	marks.changed.connect(_redraw_route)
	_refresh()


func hints() -> Array:
	return [
		[&"ui_accept", "Marcar destino"],
		[&"ui_option_b", "Voltar a Ravi"],
		[[&"ui_zoom_out", &"ui_zoom_in"], "Escala"],
		[&"ui_cancel", "Fechar"],
	]


func handle(event: InputEvent) -> bool:
	if event is InputEventMouseMotion:
		var motion := event as InputEventMouseMotion
		_pointer = get_local_mouse_position()
		if _is_dragging:
			_view.center -= (
				motion.relative / get_viewport().get_screen_transform().get_scale() / _view.zoom
			)
		_refresh()
		return false
	if event is InputEventMouseButton:
		return _mouse(event as InputEventMouseButton)
	if event.is_action_pressed(&"ui_accept"):
		_mark(size * 0.5 if InputGlyphs.is_gamepad() or _pointer == Vector2.INF else _pointer)
		return true
	if event.is_action_pressed(&"ui_option_b"):
		var here := Game.player.global_position
		_view.center = Vector2(here.x, here.z)
		_refresh()
		return true
	return false


func _mouse(click: InputEventMouseButton) -> bool:
	match click.button_index:
		MOUSE_BUTTON_WHEEL_UP:
			_zoom_at(1.15, _pointer)
		MOUSE_BUTTON_WHEEL_DOWN:
			_zoom_at(1.0 / 1.15, _pointer)
		MOUSE_BUTTON_LEFT:
			_is_dragging = click.pressed
			return false
		MOUSE_BUTTON_RIGHT:
			if click.pressed:
				_mark(get_local_mouse_position())
		_:
			return false
	return true


func _process(delta: float) -> void:
	if stack == null or stack.top() != self:
		return
	var way := Input.get_vector(&"ui_left", &"ui_right", &"ui_up", &"ui_down")
	var closer := Input.get_axis(&"ui_zoom_out", &"ui_zoom_in")
	if way == Vector2.ZERO and closer == 0.0:
		return
	_view.center += way * PAN_SPEED * delta / _view.zoom
	if closer != 0.0:
		_zoom_at(1.0 + closer * delta * 1.6, size * 0.5)
	_refresh()


func _zoom_at(factor: float, point: Vector2) -> void:
	var anchor := size * 0.5 if point == Vector2.INF else point
	var before := _view.view_to_world(anchor)
	_view.zoom = clampf(_view.zoom * factor, MIN_ZOOM, MAX_ZOOM)
	_view.center += before - _view.view_to_world(anchor)
	_refresh()


func _refresh() -> void:
	var limit := Vector2.ONE * MapLayout.WORLD_HALF
	_view.center = _view.center.clamp(-limit, limit)
	_view.refresh()
	var at := _pointer if _pointer != Vector2.INF else size * 0.5
	var poi := _place_at(at)
	_overlay.highlighted = poi.get("id", &"")
	_overlay.queue_redraw()
	if poi.is_empty():
		var world := _view.view_to_world(at)
		_title.text = MapLayout.region_at(world.x, world.y)["name"]
		_detail.text = ""
	else:
		_title.text = poi["name"]
		_detail.text = UiFormat.hours(poi["hours"])
		if int(poi["price"]) > 0 and not Economy.owns(poi["id"]):
			_detail.text += "\nÀ venda por " + UiFormat.money(poi["price"])


func _redraw_route() -> void:
	var marks := InterfaceRoot.current().marks
	_view.sheet.set_route(marks.route.line, UiPalette.marker(&"waypoint"))
	_overlay.queue_redraw()


func _place_at(point: Vector2) -> Dictionary:
	var best: Dictionary = {}
	var best_gap := PICK_RADIUS
	for poi in PoiCatalog.all():
		if poi["secret"] or poi["kind"] not in MapOverlay.PLACE_KINDS:
			continue
		var gap := _view.world_to_view(Vector2(poi["pos"].x, poi["pos"].z)).distance_to(point)
		if gap < best_gap:
			best_gap = gap
			best = poi
	return best


## Second mark on the same spot removes it.
func _mark(point: Vector2) -> void:
	var marks := InterfaceRoot.current().marks
	var target := _view.view_to_world(point)
	var poi := _place_at(point)
	if not poi.is_empty():
		target = Vector2(poi["pos"].x, poi["pos"].z)
	if marks.has_waypoint:
		var old := _view.world_to_view(Vector2(marks.waypoint.x, marks.waypoint.z))
		if old.distance_to(point) < PICK_RADIUS:
			marks.clear_waypoint()
			UiSound.back()
			return
	marks.set_waypoint(Vector3(target.x, MapLayout.height_at(target.x, target.y), target.y))
	marks.follow(Game.player.global_position, 10.0)
	UiSound.accept()
