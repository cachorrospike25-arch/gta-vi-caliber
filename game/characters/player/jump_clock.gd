class_name JumpClock
extends RefCounted
## Coyote time and jump buffering, shared by every state that can jump.

var _since_grounded: float = 1.0
var _since_pressed: float = 1.0
var _spent: bool = false


func tick(delta: float, on_floor: bool, pressed: bool) -> void:
	if on_floor:
		_since_grounded = 0.0
		_spent = false
	else:
		_since_grounded += delta
	_since_pressed = 0.0 if pressed else _since_pressed + delta


func is_ready() -> bool:
	return PlayerMotion.should_jump(
		_since_grounded, PlayerTuning.COYOTE_TIME, _since_pressed, PlayerTuning.JUMP_BUFFER, _spent
	)


## For states where the floor does not matter (water, slopes).
func pressed_recently() -> bool:
	return _since_pressed <= PlayerTuning.JUMP_BUFFER


func spend() -> void:
	_spent = true
	_since_pressed = PlayerTuning.JUMP_BUFFER + 1.0
