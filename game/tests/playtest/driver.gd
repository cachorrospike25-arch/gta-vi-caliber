extends RefCounted
## Hands and eyes of the scripted playtest: presses input actions, waits in
## physics ticks and records checks on real game state.

var tree: SceneTree
var player: Player = null
var passed: int = 0
var failures: Array[String] = []
## Measured feel numbers, printed at the end.
var numbers: Dictionary = {}

var _held: Array[StringName] = []


func _init(scene_tree: SceneTree) -> void:
	tree = scene_tree


func hold(action: StringName, strength: float = 1.0) -> void:
	Input.action_press(action, strength)
	if action not in _held:
		_held.append(action)


func release(action: StringName) -> void:
	Input.action_release(action)
	_held.erase(action)


func release_all() -> void:
	for action: StringName in _held.duplicate():
		release(action)


func tap(action: StringName, count: int = 3) -> void:
	hold(action)
	await ticks(count)
	release(action)
	await ticks(1)


func ticks(count: int) -> void:
	for _i in count:
		await tree.physics_frame


func seconds(time: float) -> void:
	await ticks(ceili(time * Engine.physics_ticks_per_second))


## Waits for a condition; false when it did not come true in time.
func until(condition: Callable, limit: float) -> bool:
	for _i in ceili(limit * Engine.physics_ticks_per_second):
		if condition.call():
			return true
		await tree.physics_frame
	return condition.call()


func check(label: String, ok: bool, detail: Variant = "") -> bool:
	if ok:
		passed += 1
	else:
		failures.append("%s (%s)" % [label, detail] if str(detail) != "" else label)
		print("  FAIL ", failures[-1])
	return ok


func near(label: String, value: float, wanted: float, tolerance: float) -> bool:
	return check(label, absf(value - wanted) <= tolerance, "%.3f, wanted %.3f" % [value, wanted])


func measure(id: String, value: float) -> void:
	numbers[id] = snappedf(value, 0.001)


## Puts the player somewhere, looking along yaw, with everything calm.
func place(at: Vector3, yaw: float = 0.0) -> void:
	release_all()
	player.change_state(&"ground")
	player.teleport(at, yaw)
	player.vitals.revive()
	await ticks(12)


func flat_speed() -> float:
	return Vector2(player.velocity.x, player.velocity.z).length()
