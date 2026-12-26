extends RefCounted
## Walk, jog, sprint, turn, jump, crouch, stairs, vault, climb, ladder and
## steep slope.

const Driver := preload("res://tests/playtest/driver.gd")
const Course := preload("res://tests/playtest/course.gd")

var _d: Driver
var _base: Vector3


func run(driver: Driver, course: Course) -> void:
	_d = driver
	_base = course.global_position
	await _ground()
	await _sprinting()
	await _turning()
	await _jumping()
	await _falling()
	await _crouching()
	await _obstacles()
	await _ladder()
	await _slope()


func _at(lane: int, z: float = 0.0, y: float = 0.05) -> Vector3:
	return _base + Vector3(Course.LANE * lane, y, z)


func _grounded() -> bool:
	return _d.player.state_id() == &"ground"


func _ground() -> void:
	var player := _d.player
	await _d.place(_at(0, 40.0))
	_d.check("stands on the floor", player.is_on_floor() and _grounded())
	_d.hold(&"move_forward", 0.4)
	await _d.seconds(1.0)
	_d.check("a light push walks", absf(_d.flat_speed() - 1.2) < 0.7, _d.flat_speed())
	_d.release_all()
	await _d.seconds(0.6)
	var start := player.global_position
	_d.hold(&"move_forward")
	_d.measure("jog: s to 95 % speed", await _seconds_to(PlayerTuning.JOG_SPEED * 0.95))
	await _d.seconds(0.5)
	_d.near("jog speed", _d.flat_speed(), PlayerTuning.JOG_SPEED, 0.1)
	_d.check("forward is where the camera looks", player.global_position.z < start.z - 2.0)
	_d.near("body faces the way it runs", angle_difference(player.facing, 0.0), 0.0, 0.05)
	_d.measure("jog: m to stop", await _stopping_distance())


func _sprinting() -> void:
	var player := _d.player
	await _d.place(_at(0, 60.0))
	_d.hold(&"sprint")
	_d.hold(&"move_forward")
	_d.measure("sprint: s to 95 % speed", await _seconds_to(PlayerTuning.SPRINT_SPEED * 0.95))
	await _d.seconds(0.7)
	_d.near("sprint speed", _d.flat_speed(), PlayerTuning.SPRINT_SPEED, 0.15)
	_d.check("sprinting costs stamina", player.vitals.stamina_ratio() < 0.95)
	_d.measure("sprint: m to stop", await _stopping_distance())
	await _d.seconds(2.5)
	_d.check("stamina comes back", player.vitals.stamina_ratio() > 0.95)


func _seconds_to(speed: float) -> float:
	var count := 0
	while _d.flat_speed() < speed and count < 240:
		await _d.ticks(1)
		count += 1
	return float(count) / float(Engine.physics_ticks_per_second)


func _stopping_distance() -> float:
	var from := _d.player.global_position
	_d.release_all()
	await _d.until(func() -> bool: return _d.flat_speed() < 0.05, 2.0)
	return from.distance_to(_d.player.global_position)


func _turning() -> void:
	var player := _d.player
	await _d.place(_at(0, 40.0))
	_d.hold(&"move_forward")
	await _d.seconds(1.0)
	_d.release(&"move_forward")
	_d.hold(&"move_back")
	var count := 0
	while player.velocity.z < PlayerTuning.JOG_SPEED * 0.9 and count < 180:
		await _d.ticks(1)
		count += 1
	_d.measure("jog: s to run the other way", count / 60.0)
	_d.check("reverses direction", player.velocity.z > 3.5, player.velocity)
	_d.release_all()


func _jumping() -> void:
	var player := _d.player
	await _d.place(_at(0, 40.0))
	var ground := player.global_position.y
	_d.hold(&"jump")
	await _d.ticks(3)
	var top := ground
	var count := 3
	while player.state_id() == &"air" and count < 200:
		await _d.ticks(1)
		top = maxf(top, player.global_position.y)
		count += 1
	_d.release_all()
	_d.measure("jump: height m", top - ground)
	_d.measure("jump: s in the air", count / 60.0)
	_d.near("jump height", top - ground, PlayerTuning.JUMP_HEIGHT, 0.12)
	_d.check("lands on the ground again", _grounded() and player.is_on_floor())


## A long drop hurts, a longer one knocks over.
func _falling() -> void:
	var player := _d.player
	player.teleport(_at(0, 30.0, 6.5))
	await _d.ticks(10)
	await _d.until(player.is_on_floor, 4.0)
	await _d.ticks(2)
	_d.check("a 6 m fall hurts", player.health < 100.0 and player.health > 40.0, player.health)
	player.teleport(_at(0, 30.0, 9.5))
	await _d.ticks(10)
	await _d.until(player.is_on_floor, 4.0)
	await _d.ticks(3)
	_d.check("a 9 m fall knocks over", player.state_id() == &"knock", player.state_id())
	_d.check("gets up again", await _d.until(_grounded, 5.0), player.state_id())


func _crouching() -> void:
	var player := _d.player
	await _d.place(_at(5, 0.0))
	await _d.tap(&"crouch")
	_d.check("crouches", player.is_crouching())
	_d.near("crouched body is low", player.body.height(), PlayerTuning.CROUCH_HEIGHT, 0.01)
	_d.hold(&"move_forward")
	await _d.seconds(0.8)
	_d.near("crouch speed", _d.flat_speed(), PlayerTuning.CROUCH_SPEED, 0.15)
	_d.check("is quiet while crouched", player.noise_radius() < 3.0, player.noise_radius())
	await _d.until(func() -> bool: return player.global_position.z < _base.z - 6.0, 4.0)
	_d.release_all()
	await _d.tap(&"crouch")
	_d.check("cannot stand up under a beam", player.is_crouching())
	_d.hold(&"move_forward")
	await _d.until(func() -> bool: return player.global_position.z < _base.z - 8.4, 4.0)
	_d.release_all()
	await _d.tap(&"crouch")
	_d.check("stands up in the open", not player.is_crouching())


func _obstacles() -> void:
	var player := _d.player
	# Stairs, at a run, without jumping.
	await _d.place(_at(1, 0.0))
	_d.hold(&"move_forward")
	await _d.until(func() -> bool: return player.global_position.z < _base.z - 7.0, 4.0)
	_d.near("walks up stairs", player.global_position.y - _base.y, 1.08, 0.05)
	_d.check("stairs keep the pace", _d.flat_speed() > 3.6, _d.flat_speed())
	# Vault: keeps running, ends behind the wall.
	await _d.place(_at(2, 0.0))
	_d.hold(&"move_forward")
	await _d.until(func() -> bool: return player.global_position.z < _base.z - 3.6, 3.0)
	await _d.tap(&"jump")
	_d.check("vaults a low wall", player.state_id() == &"ledge", player.state_id())
	await _d.until(_grounded, 2.0)
	_d.check("lands behind it", player.global_position.z < _base.z - 5.1, player.global_position)
	# Pulls up onto a block taller than itself.
	await _d.place(_at(3, -3.2))
	_d.hold(&"move_forward")
	await _d.ticks(4)
	await _d.tap(&"jump")
	_d.check("grabs a high ledge", player.state_id() == &"ledge", player.state_id())
	await _d.until(_grounded, 2.0)
	_d.release_all()
	await _d.ticks(5)
	_d.near("stands on the block", player.global_position.y - _base.y, 1.9, 0.06)


func _ladder() -> void:
	var player := _d.player
	var on_ladder := func() -> bool: return player.state_id() == &"ladder"
	await _d.place(_at(4, -2.9))
	_d.hold(&"move_forward")
	_d.check("walks onto a ladder", await _d.until(on_ladder, 2.0), player.state_id())
	await _d.until(_grounded, 6.0)
	_d.release_all()
	await _d.ticks(10)
	_d.near("climbs to the top", player.global_position.y - _base.y, 4.0, 0.1)
	# And back down, stepping off the edge onto it.
	player.camera.look(PI, 0.0)
	_d.hold(&"move_forward")
	_d.check("gets on from above", await _d.until(on_ladder, 3.0), player.state_id())
	_d.release_all()
	player.camera.look(0.0, 0.0)
	_d.hold(&"move_back")
	await _d.until(_grounded, 6.0)
	_d.release_all()
	_d.near("gets back down", player.global_position.y - _base.y, 0.0, 0.1)


func _slope() -> void:
	var player := _d.player
	player.teleport(_at(6, -9.3, 7.2))
	var sliding := func() -> bool: return player.state_id() == &"slide"
	_d.check("slides off a steep slope", await _d.until(sliding, 3.0), player.state_id())
	await _d.until(_grounded, 5.0)
	_d.check("arrives at the bottom", player.global_position.y - _base.y < 0.6)
