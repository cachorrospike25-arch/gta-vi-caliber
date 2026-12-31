class_name RaceTracker
extends RefCounted
## Who is ahead: counts gates per racer and breaks ties by the distance to
## the next gate. Pure logic, unit-tested.

var gates: Array[Vector3] = []
var laps: int = 1
var gate_radius: float = 14.0

var _passed: Dictionary = {}
var _gap: Dictionary = {}
var _finish_order: Array[StringName] = []


func _init(gate_list: Array[Vector3], lap_count: int, radius: float) -> void:
	gates = gate_list
	laps = maxi(lap_count, 1)
	gate_radius = radius


func enter(racer: StringName) -> void:
	_passed[racer] = 0
	_gap[racer] = INF


func total() -> int:
	return gates.size() * laps


func passed(racer: StringName) -> int:
	return _passed.get(racer, 0)


func has_finished(racer: StringName) -> bool:
	return passed(racer) >= total()


func next_gate(racer: StringName) -> Vector3:
	return gates[passed(racer) % gates.size()]


func lap(racer: StringName) -> int:
	return mini(passed(racer) / gates.size() + 1, laps)


## Feeds a position; true when the racer has just passed their next gate.
func update(racer: StringName, position: Vector3) -> bool:
	if has_finished(racer):
		return false
	var gate := next_gate(racer)
	var gap := Vector2(position.x - gate.x, position.z - gate.z).length()
	_gap[racer] = gap
	if gap > gate_radius:
		return false
	_passed[racer] += 1
	_gap[racer] = INF
	if has_finished(racer):
		_finish_order.append(racer)
	return true


## 1 = leading.
func rank(racer: StringName) -> int:
	if racer in _finish_order:
		return _finish_order.find(racer) + 1
	var place := 1
	for other: StringName in _passed:
		if other != racer and _is_ahead(other, racer):
			place += 1
	return place


func _is_ahead(other: StringName, racer: StringName) -> bool:
	if _passed[other] != _passed[racer]:
		return _passed[other] > _passed[racer]
	return _gap[other] < _gap[racer]
