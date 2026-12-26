class_name PlayerVitals
extends RefCounted
## Health, armour, stamina and breath: numbers and rules only. Player feeds it
## time and damage and turns its signals into Events and animation.

signal health_changed
signal armor_changed
signal stamina_changed(ratio: float)
signal breath_changed(ratio: float)
signal ran_out(cause: StringName)

## Damage kinds a vest does nothing against.
const UNARMORED: Array[StringName] = [
	&"fall", &"drown", &"vehicle", &"hunger", &"smoke", &"unknown"
]
const MAX_ARMOR: float = 100.0

var max_health: float = 100.0
var health: float = 100.0
var armor: float = 0.0
var stamina: float = PlayerTuning.STAMINA_MAX
var breath: float = PlayerTuning.BREATH_SECONDS
var breath_capacity: float = PlayerTuning.BREATH_SECONDS
## True after stamina ran dry until enough of it came back.
var winded: bool = false
## Seconds of free stamina left (energy drink).
var boost_left: float = 0.0

var _since_hurt: float = 100.0
var _since_effort: float = 100.0
var _shown_stamina: float = 1.0
var _shown_breath: float = 1.0


## Splits damage between vest and body. Returns the health actually lost.
func hurt(amount: float, kind: StringName = &"unknown") -> float:
	if health <= 0.0 or amount <= 0.0:
		return 0.0
	_since_hurt = 0.0
	var split := split_damage(amount, armor, kind)
	if split.y > 0.0:
		armor = maxf(armor - split.y, 0.0)
		armor_changed.emit()
	var lost := minf(split.x, health)
	health -= lost
	health_changed.emit()
	if health <= 0.0:
		health = 0.0
		ran_out.emit(kind)
	return lost


## x: damage to health, y: damage soaked by the vest.
static func split_damage(amount: float, vest: float, kind: StringName) -> Vector2:
	if vest <= 0.0 or kind in UNARMORED:
		return Vector2(amount, 0.0)
	var soaked := minf(amount * PlayerTuning.ARMOR_SHARE, vest)
	return Vector2(amount - soaked, soaked)


## Returns how much was restored (0 when already full or down).
func heal(amount: float) -> float:
	if health <= 0.0:
		return 0.0
	var before := health
	health = minf(health + maxf(amount, 0.0), max_health)
	if health != before:
		health_changed.emit()
	return health - before


func add_armor(amount: float) -> float:
	var before := armor
	armor = clampf(armor + amount, 0.0, MAX_ARMOR)
	if armor != before:
		armor_changed.emit()
	return armor - before


func revive(share: float = 1.0) -> void:
	health = max_health * clampf(share, 0.05, 1.0)
	stamina = PlayerTuning.STAMINA_MAX
	breath = breath_capacity
	winded = false
	_since_hurt = 100.0
	health_changed.emit()


func can_afford(cost: float) -> bool:
	return boost_left > 0.0 or stamina >= cost


## One-off effort (jump, dodge). False when too tired; nothing is spent then.
func spend(cost: float) -> bool:
	if not can_afford(cost):
		return false
	_since_effort = 0.0
	if boost_left <= 0.0:
		stamina = maxf(stamina - cost, 0.0)
	return true


## Continuous effort (sprint). False once winded.
func drain(rate: float, delta: float) -> bool:
	if winded:
		return false
	_since_effort = 0.0
	if boost_left <= 0.0:
		stamina = maxf(stamina - rate * delta, 0.0)
		winded = stamina <= 0.0
	return not winded


## Advances recovery. `calm` slows regeneration when false (still jogging).
func tick(delta: float, underwater: bool, calm: bool = true) -> void:
	_since_hurt += delta
	_since_effort += delta
	boost_left = maxf(boost_left - delta, 0.0)
	if _since_effort > PlayerTuning.STAMINA_DELAY:
		var rate := PlayerTuning.STAMINA_REGEN * (1.0 if calm else 0.5)
		stamina = minf(stamina + rate * delta, PlayerTuning.STAMINA_MAX)
	if winded and stamina >= PlayerTuning.STAMINA_RECOVER:
		winded = false
	_tick_breath(delta, underwater)
	var ceiling := max_health * PlayerTuning.REGEN_SHARE
	if health > 0.0 and health < ceiling and _since_hurt > PlayerTuning.REGEN_DELAY:
		health = minf(health + PlayerTuning.REGEN_RATE * delta, ceiling)
		health_changed.emit()
	if absf(stamina_ratio() - _shown_stamina) > 0.004:
		_shown_stamina = stamina_ratio()
		stamina_changed.emit(_shown_stamina)


func _tick_breath(delta: float, underwater: bool) -> void:
	if underwater:
		breath = maxf(breath - delta, 0.0)
		if breath <= 0.0:
			hurt(PlayerTuning.DROWN_DAMAGE * delta, &"drown")
	else:
		breath = minf(breath + delta * breath_capacity * 0.35, breath_capacity)
	if absf(breath_ratio() - _shown_breath) > 0.004:
		_shown_breath = breath_ratio()
		breath_changed.emit(_shown_breath)


## The diving kit swaps the lungs for a tank; the share left is kept.
func set_breath_capacity(seconds: float) -> void:
	var share := breath_ratio()
	breath_capacity = maxf(seconds, 1.0)
	breath = breath_capacity * share


func stamina_ratio() -> float:
	return stamina / PlayerTuning.STAMINA_MAX


func breath_ratio() -> float:
	return breath / breath_capacity


## 0 while healthy, rising to 1 at death's door. Drives the screen effect.
func low_health_strength() -> float:
	return clampf(1.0 - health / (max_health * PlayerTuning.LOW_HEALTH), 0.0, 1.0)


func to_dict() -> Dictionary:
	return {"health": health, "armor": armor, "stamina": stamina}


func from_dict(data: Dictionary) -> void:
	health = clampf(float(data.get("health", max_health)), 1.0, max_health)
	armor = clampf(float(data.get("armor", 0.0)), 0.0, MAX_ARMOR)
	stamina = clampf(
		float(data.get("stamina", PlayerTuning.STAMINA_MAX)), 0.0, PlayerTuning.STAMINA_MAX
	)
	breath = breath_capacity
	winded = false
	health_changed.emit()
	armor_changed.emit()
