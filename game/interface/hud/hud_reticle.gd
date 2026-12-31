class_name HudReticle
extends Control
## Centre of the screen: crosshair, hit marks, progress ring, direction of
## damage and the red edges of low health.

const HIT_SECONDS: float = 0.22
const DAMAGE_SECONDS: float = 1.1

var _hit_left: float = 0.0
var _hit_kind: StringName = &""
var _wounds: Array[Dictionary] = []
var _low: float = 0.0
var _player: Player


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## Connects to a new session's player.
func follow(player: Player) -> void:
	_player = player
	_wounds.clear()
	player.equipment.hit_marker.connect(_on_hit)
	player.damaged.connect(
		func(_amount: float, angle: float) -> void:
			_wounds.append({"angle": angle, "left": DAMAGE_SECONDS})
	)


func _process(delta: float) -> void:
	if not is_instance_valid(_player):
		return
	_hit_left -= delta
	for wound in _wounds:
		wound["left"] -= delta
	_wounds = _wounds.filter(func(wound: Dictionary) -> bool: return wound["left"] > 0.0)
	_low = _player.vitals.low_health_strength()
	queue_redraw()


func _draw() -> void:
	if not is_instance_valid(_player):
		return
	var middle := size * 0.5
	if _low > 0.01 and bool(UiPrefs.read(&"flash_effects")):
		_draw_edges(_low)
	for wound in _wounds:
		var tint := Color(UiPalette.DANGER, wound["left"] / DAMAGE_SECONDS)
		var angle: float = wound["angle"] - PI * 0.5
		draw_arc(middle, 150.0, angle - 0.3, angle + 0.3, 20, tint, 8.0, true)
	if _player.action_progress > 0.0:
		draw_arc(middle, 30.0, 0.0, TAU, 40, Color(UiPalette.DEEP, 0.7), 7.0, true)
		var stop := -PI * 0.5 + TAU * _player.action_progress
		draw_arc(middle, 30.0, -PI * 0.5, stop, 40, UiPalette.SAND, 5.0, true)
	if bool(UiPrefs.read(&"crosshair")):
		_draw_crosshair(middle)
	if _hit_left > 0.0:
		var tint := UiPalette.DANGER if _hit_kind in [&"critical", &"down"] else UiPalette.IVORY
		for way: Vector2 in [Vector2(1, 1), Vector2(1, -1), Vector2(-1, 1), Vector2(-1, -1)]:
			draw_line(middle + way * 9.0, middle + way * 17.0, tint, 2.5, true)


func _draw_crosshair(middle: Vector2) -> void:
	var hands := _player.equipment
	var tint := UiPalette.RUST_BRIGHT if hands.target != null else UiPalette.IVORY
	var gap := maxf(hands.spread_pixels(), 4.0)
	match hands.crosshair:
		&"dot", &"throw":
			draw_circle(middle, 3.5, Color(UiPalette.DEEP, 0.8), true, -1.0, true)
			draw_circle(middle, 2.2, tint, true, -1.0, true)
		&"circle":
			draw_arc(middle, gap, 0.0, TAU, 40, Color(UiPalette.DEEP, 0.7), 4.0, true)
			draw_arc(middle, gap, 0.0, TAU, 40, tint, 2.0, true)
		&"cross", &"scope":
			for way: Vector2 in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
				var from := middle + way * gap
				draw_line(from, from + way * 10.0, Color(UiPalette.DEEP, 0.7), 4.0)
				draw_line(from, from + way * 10.0, tint, 2.0)


func _draw_edges(strength: float) -> void:
	var deep := Color(UiPalette.DANGER, 0.34 * strength)
	var clear := Color(UiPalette.DANGER, 0.0)
	var depth := size.y * 0.24
	var corners := [Vector2.ZERO, Vector2(size.x, 0), size, Vector2(0, size.y)]
	var inner := Rect2(Vector2.ZERO, size).grow(-depth)
	var inside := [
		inner.position,
		Vector2(inner.end.x, inner.position.y),
		inner.end,
		Vector2(inner.position.x, inner.end.y)
	]
	for i in 4:
		var next := (i + 1) % 4
		draw_polygon(
			PackedVector2Array([corners[i], corners[next], inside[next], inside[i]]),
			PackedColorArray([deep, deep, clear, clear])
		)


func _on_hit(kind: StringName) -> void:
	_hit_kind = kind
	_hit_left = HIT_SECONDS
