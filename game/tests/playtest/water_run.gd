extends RefCounted
## Falling into the sea, swimming, diving, running out of air, getting out.

const Driver := preload("res://tests/playtest/driver.gd")
const Course := preload("res://tests/playtest/course.gd")
const SEA := Vector3(0.0, 0.0, 2700.0)

var _d: Driver


func run(driver: Driver, course: Course) -> void:
	_d = driver
	course.pier(SEA - course.global_position)
	await _swim()
	await _dive()
	await _climb_out()


func _swim() -> void:
	var player := _d.player
	await _d.place(SEA + Vector3(0.0, 2.0, 0.0))
	var swims := await _d.until(player.is_swimming, 3.0)
	_d.check("falls into the sea and swims", swims, player.state_id())
	await _d.seconds(2.0)
	_d.near("floats at the waterline", player.water_depth, PlayerTuning.FLOAT_DEPTH, 0.3)
	var from := player.global_position
	_d.hold(&"move_forward")
	await _d.seconds(1.5)
	_d.check(
		"swims forward", player.global_position.z < from.z - 1.5, player.global_position - from
	)
	_d.release_all()
	_d.check("breathes on the surface", player.vitals.breath_ratio() > 0.99)


func _dive() -> void:
	var player := _d.player
	_d.hold(&"crouch")
	await _d.seconds(2.0)
	_d.release_all()
	_d.check("dives", player.is_swimming() and player.water_depth > 3.0, player.water_depth)
	_d.check("holds its breath", player.vitals.breath_ratio() < 0.99, player.vitals.breath_ratio())
	player.vitals.breath = 0.2
	var health := player.health
	await _d.seconds(1.0)
	_d.check("runs out of air", player.health < health - 5.0, player.health)
	_d.hold(&"jump")
	var up := await _d.until(func() -> bool: return player.water_depth < 1.7, 8.0)
	_d.release_all()
	_d.check("comes up for air", up, player.water_depth)
	await _d.seconds(1.5)
	_d.check("catches its breath", player.vitals.breath_ratio() > 0.4, player.vitals.breath_ratio())


func _climb_out() -> void:
	var player := _d.player
	player.teleport(SEA + Vector3(0.0, -1.2, -4.4))
	player.vitals.revive()
	await _d.ticks(30)
	await _d.tap(&"jump")
	_d.check("pulls up onto a pier", player.state_id() == &"ledge", player.state_id())
	await _d.until(func() -> bool: return player.state_id() == &"ground", 3.0)
	_d.near("stands on the pier", player.global_position.y, 0.8, 0.1)
