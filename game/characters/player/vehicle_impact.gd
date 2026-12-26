class_name VehicleImpact
extends RefCounted
## Being hit by vehicles. To a rigid car a kinematic body is an immovable
## post, so contact is found here first: slow cars nudge the player aside,
## fast ones hurt and throw, and the two bodies ignore each other for a
## moment so the car drives on.

const SCAN_SECONDS: float = 0.15
const SCAN_RANGE: float = 24.0
const IGNORE_SECONDS: float = 1.2
const LIGHT_SPEED: float = 5.5
const UNTOUCHABLE: Array[StringName] = [&"vehicle", &"downed", &"ledge"]

var _player: Player
var _near: Array[Vehicle] = []
var _timer: float = 0.0
## Vehicle -> seconds until it can hit again.
var _ignored: Dictionary = {}


func _init(player: Player) -> void:
	_player = player


func tick(delta: float) -> void:
	_tick_ignored(delta)
	if _player.state_id() in UNTOUCHABLE:
		return
	_timer -= delta
	if _timer <= 0.0:
		_timer = SCAN_SECONDS
		_scan()
	for car in _near:
		if is_instance_valid(car) and not _ignored.has(car):
			_check(car, delta)


## Also used after stepping out of a moving car, so it does not run over the
## one who just jumped.
func ignore(car: Vehicle, seconds: float = IGNORE_SECONDS) -> void:
	if not _ignored.has(car):
		_player.add_collision_exception_with(car)
		car.add_collision_exception_with(_player)
	_ignored[car] = seconds


func _scan() -> void:
	_near.clear()
	for node in _player.get_tree().get_nodes_in_group("vehicles"):
		var car := node as Vehicle
		if car == null or car.linear_velocity.length_squared() < 0.09:
			continue
		if (
			car.global_position.distance_squared_to(_player.global_position)
			< SCAN_RANGE * SCAN_RANGE
		):
			_near.append(car)


func _check(car: Vehicle, delta: float) -> void:
	var size := car.spec.size if car.spec != null else Vector3(1.9, 1.5, 4.2)
	var chest := _player.global_position + Vector3.UP * 0.7
	var local := car.global_transform.affine_inverse() * chest
	var half := size * 0.5
	var nearest := (local - Vector3(0.0, half.y, 0.0)).clamp(-half, half)
	nearest.y += half.y
	var away := car.global_basis * (local - nearest)
	var gap := away.length() - PlayerTuning.RADIUS
	var motion := car.linear_velocity
	away.y = 0.0
	var way := away.normalized() if away.length() > 0.02 else motion.normalized()
	var closing := motion.dot(way) - maxf(_player.velocity.dot(way), 0.0)
	if closing <= 0.2 or gap > closing * delta * 1.6 + 0.05:
		return
	if closing < PlayerTuning.KNOCK_SPEED:
		_player.move_and_collide(way * closing * delta * 1.15)
		return
	_strike(car, way, closing)


func _strike(car: Vehicle, way: Vector3, closing: float) -> void:
	ignore(car)
	var driver := car.get_driver()
	var damage := PlayerMotion.impact_damage(
		closing, PlayerTuning.KNOCK_SPEED, PlayerTuning.KNOCK_DAMAGE
	)
	var push := PlayerMotion.knock_velocity(car.linear_velocity, way)
	var light := closing < LIGHT_SPEED
	if light:
		push = way * closing
	Sound.play_at(&"impact_body", _player.global_position, clampf(closing - 8.0, -8.0, 4.0))
	_player.change_state(&"knock", {"velocity": push, "light": light})
	_player.apply_damage(
		damage, {"source": driver if driver != null else car, "kind": &"vehicle", "direction": way}
	)


func _tick_ignored(delta: float) -> void:
	if _ignored.is_empty():
		return
	for car: Variant in _ignored.keys():
		_ignored[car] -= delta
		if _ignored[car] > 0.0 and is_instance_valid(car):
			continue
		_ignored.erase(car)
		if is_instance_valid(car):
			_player.remove_collision_exception_with(car)
			(car as Vehicle).remove_collision_exception_with(_player)
