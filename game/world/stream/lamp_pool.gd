class_name LampPool
extends Node3D
## A few real lights that serve the lamps nearest to the camera. Everything
## further away glows by its material only.

## Number of real lights per quality level.
const COUNTS: PackedInt32Array = [5, 9, 14, 20]
const REACH: float = 75.0
const PERIOD: float = 0.2

## tile -> [position, colour, range, always on]
var _lamps: Dictionary = {}
var _lights: Array[OmniLight3D] = []
var _targets: Array = []
var _wait: float = 0.0


func set_lamps(tile: Vector2i, lamps: Array) -> void:
	if not lamps.is_empty():
		_lamps[tile] = lamps


func drop(tile: Vector2i) -> void:
	_lamps.erase(tile)


func update(delta: float, view: Vector3, heading: Vector3) -> void:
	_wait -= delta
	if _wait <= 0.0:
		_wait = PERIOD
		_assign(view + heading.limit_length(20.0))
	for i in _lights.size():
		var light := _lights[i]
		var target: Variant = _targets[i]
		var is_there: bool = target != null and light.position.is_equal_approx(target[0])
		var goal := 0.0
		if is_there:
			goal = _power(target)
		light.light_energy = move_toward(light.light_energy, goal, delta * 6.0)
		if target != null and not is_there and light.light_energy < 0.02:
			light.position = target[0]
			light.light_color = target[1]
			light.omni_range = target[2]
		light.visible = light.light_energy > 0.01


func _power(lamp: Array) -> float:
	var strength := 1.5 + float(lamp[2]) * 0.11
	return strength if lamp.size() > 3 and lamp[3] else strength * WorldMaterials.night


func _assign(view: Vector3) -> void:
	var count := COUNTS[clampi(int(Settings.value(&"quality")), 0, 3)]
	while _lights.size() < count:
		var light := OmniLight3D.new()
		light.light_energy = 0.0
		light.omni_attenuation = 1.1
		light.light_specular = 0.6
		light.distance_fade_enabled = true
		light.distance_fade_begin = REACH * 0.8
		light.distance_fade_length = REACH * 0.4
		light.visible = false
		add_child(light)
		_lights.append(light)
		_targets.append(null)
	var found: Array = []
	for lamps: Array in _lamps.values():
		for lamp: Array in lamps:
			var gap := view.distance_to(lamp[0])
			if gap < REACH and _power(lamp) > 0.05:
				found.append([gap, lamp])
	found.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	var wanted: Array = []
	for i in mini(count, found.size()):
		wanted.append(found[i][1])
	# Lights keep a lamp that is still wanted; the others take what is left.
	for i in _targets.size():
		if _targets[i] != null and wanted.has(_targets[i]):
			wanted.erase(_targets[i])
		else:
			_targets[i] = null
	for i in _targets.size():
		if _targets[i] == null and not wanted.is_empty():
			_targets[i] = wanted.pop_front()
