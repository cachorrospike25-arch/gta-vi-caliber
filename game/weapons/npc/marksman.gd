class_name Marksman
extends RefCounted
## How well somebody shoots: a moment to react, aim that settles while the
## target stays in view, bursts with pauses. Pure numbers, no nodes.

const SETTLE_SECONDS: float = 2.2
const SHAKEN_SECONDS: float = 1.4

## 0 clumsy .. 1 expert.
var skill: float = 0.5
var burst_left: int = 0

var _rate: float = 4.0
var _automatic: bool = false
var _tracking: float = 0.0
var _cooldown: float = 0.0
var _shaken: float = 0.0
var _random: RandomNumberGenerator = RandomNumberGenerator.new()


func _init(new_skill: float, equipment: Dictionary, random_seed: int = 0) -> void:
	skill = clampf(new_skill, 0.0, 1.0)
	_automatic = equipment.get("class", &"shot") == &"auto"
	# People do not pull a trigger as fast as the mechanism allows.
	_rate = minf(float(equipment.get("rate", 4.0)), 9.0 if _automatic else 3.2)
	if random_seed != 0:
		_random.seed = random_seed


## Advances one tick. True when a shot goes off now.
func tick(delta: float, sees: bool, ready: bool) -> bool:
	_cooldown = maxf(_cooldown - delta, 0.0)
	_shaken = maxf(_shaken - delta / SHAKEN_SECONDS, 0.0)
	if not sees:
		_tracking = maxf(_tracking - delta * 0.6, 0.0)
		return false
	_tracking += delta
	if not ready or _tracking < reaction() or _cooldown > 0.0:
		return false
	if burst_left <= 0:
		burst_left = _random.randi_range(4, 7) if _automatic else _random.randi_range(1, 3)
	burst_left -= 1
	_cooldown = 1.0 / _rate
	if burst_left <= 0:
		_cooldown = lerpf(1.5, 0.7, skill) * _random.randf_range(0.8, 1.3)
	return true


func reaction() -> float:
	return lerpf(1.1, 0.4, skill)


## Being hit spoils the aim for a moment.
func rattle() -> void:
	_shaken = 1.0


## Half-angle in degrees of the cone the next shot falls into.
func error(target_speed: float, target_is_low: bool) -> float:
	var settled := smoothstep(0.0, SETTLE_SECONDS, _tracking)
	var angle := lerpf(4.4, 1.2, skill) * lerpf(2.4, 1.0, settled)
	angle += clampf(target_speed, 0.0, 12.0) * lerpf(0.5, 0.22, skill)
	return angle * (1.0 + _shaken) * (1.2 if target_is_low else 1.0)
