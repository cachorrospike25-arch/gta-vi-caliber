class_name HudVitals
extends Control
## Health, armour, stamina and breath as thin gauges under the minimap.

const BOX := Vector2(330.0, 34.0)

var _health: float = 1.0
var _shown_health: float = 1.0
var _armor: float = 0.0
var _stamina: float = 1.0
var _breath: float = 1.0
var _time: float = 0.0


func _init() -> void:
	custom_minimum_size = BOX
	size = BOX
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(delta: float) -> void:
	var player := Game.player
	if player == null or not is_visible_in_tree():
		return
	_time += delta
	_health = player.health / maxf(player.max_health, 1.0)
	_armor = player.armor / PlayerVitals.MAX_ARMOR
	_stamina = player.vitals.stamina_ratio()
	_breath = player.vitals.breath_ratio()
	_shown_health = move_toward(_shown_health, _health, delta * 0.45)
	if _health > _shown_health:
		_shown_health = _health
	queue_redraw()


func _draw() -> void:
	var half := (size.x - 8.0) * 0.5
	var low := _health < 0.3
	var tint := UiPalette.TEAL_BRIGHT
	if low:
		tint = UiPalette.DANGER.lerp(UiPalette.IVORY, 0.35 + 0.35 * sin(_time * 7.0))
	_gauge(Rect2(0, 0, half, 14), _health, tint, _shown_health)
	_gauge(Rect2(half + 8.0, 0, half, 14), _armor, UiPalette.marker(&"police"), 0.0)
	_gauge(Rect2(0, 20, half, 7), _stamina, UiPalette.BUOY, 0.0)
	if _breath < 0.999:
		_gauge(Rect2(half + 8.0, 20, half, 7), _breath, UiPalette.IVORY, 0.0)


func _gauge(box: Rect2, ratio: float, tint: Color, ghost: float) -> void:
	draw_rect(box, Color(UiPalette.DEEP, 0.82))
	var room := box.grow(-2.0)
	if ghost > ratio:
		draw_rect(Rect2(room.position, Vector2(room.size.x * ghost, room.size.y)), UiPalette.DANGER)
	if ratio > 0.0:
		draw_rect(
			Rect2(room.position, Vector2(room.size.x * clampf(ratio, 0.0, 1.0), room.size.y)), tint
		)
