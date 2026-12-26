class_name MeleeCombo
extends RefCounted
## Turns button presses into a chain of strikes: tap for light, hold for
## heavy, and one press is remembered while the current swing finishes.
## No scene access; covered by tests/unit/test_gameplay_combat.gd.

const HEAVY_HOLD: float = 0.3
## Time after a swing in which the next press continues the chain.
const CHAIN_WINDOW: float = 0.6
const CHAIN_LENGTH: int = 3
## Damage share of each light strike; the last one is the finisher.
const CHAIN_SCALE: Array[float] = [1.0, 1.1, 1.45]

## Position in the chain of the strike that started last (0-based).
var step: int = -1

var _held: float = -1.0
var _busy: float = 0.0
var _since_swing: float = 10.0
var _queued: StringName = &""


## Feeds one tick of input. Returns &"light" or &"heavy" when a strike starts
## now, else &"".
func tick(delta: float, pressed: bool, held: bool) -> StringName:
	_busy = maxf(_busy - delta, 0.0)
	if _busy <= 0.0:
		_since_swing += delta
	if pressed:
		_held = 0.0
	elif _held >= 0.0:
		_held += delta
	if _held >= HEAVY_HOLD and held:
		_queued = &"heavy"
		_held = -1.0
	elif _held >= 0.0 and not held:
		_queued = &"light"
		_held = -1.0
	if _busy > 0.0 or _queued == &"":
		return &""
	var strike := _queued
	_queued = &""
	return strike


## The caller started a strike that lasts `seconds`.
func begin(strike: StringName, seconds: float) -> void:
	if strike == &"heavy" or _since_swing > CHAIN_WINDOW:
		step = 0
	else:
		step = (step + 1) % CHAIN_LENGTH
	_busy = seconds
	_since_swing = 0.0


func is_finisher(strike: StringName) -> bool:
	return strike == &"heavy" or step == CHAIN_LENGTH - 1


func damage_scale(strike: StringName) -> float:
	return 1.0 if strike == &"heavy" else CHAIN_SCALE[maxi(step, 0)]


func is_busy() -> bool:
	return _busy > 0.0


func reset() -> void:
	step = -1
	_held = -1.0
	_busy = 0.0
	_since_swing = 10.0
	_queued = &""
