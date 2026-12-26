class_name LensBehaviour
extends HandBehaviour
## Binoculars and the photo camera: aim to look through, wheel to zoom, fire
## to take a picture.

const ZOOM_STEP: float = 1.35
const SHUTTER_SECONDS: float = 0.8

var _zoom: float = 1.0
var _raise: float = 0.0
var _shutter: float = 0.0


func take(new_item: ItemDef) -> void:
	super(new_item)
	_zoom = _limits().x


func _limits() -> Vector2:
	return data.get("zoom", Vector2(1.0, 4.0))


func tick(delta: float) -> void:
	_shutter = maxf(_shutter - delta, 0.0)
	_raise = move_toward(_raise, 1.0 if player.input.aim else 0.0, delta * 5.0)
	if not uses_lens():
		return
	if player.input.cycle != 0:
		var factor := ZOOM_STEP if player.input.cycle < 0 else 1.0 / ZOOM_STEP
		_zoom = clampf(_zoom * factor, _limits().x, _limits().y)
	if player.input.fire_pressed and _shutter <= 0.0 and data["tool"] == &"camera":
		_shutter = SHUTTER_SECONDS
		PhotoShot.take(player)


func crosshair() -> StringName:
	return &"lens" if uses_lens() else &"none"


func zoom() -> float:
	return _zoom if player.input.aim else 1.0


func uses_lens() -> bool:
	return _raise > 0.55 and hands.is_aiming()


func aim_weight() -> float:
	return _raise


func grip() -> StringName:
	return &"two_hand"
