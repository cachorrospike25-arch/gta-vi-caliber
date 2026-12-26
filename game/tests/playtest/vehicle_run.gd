extends RefCounted
## Getting in, driving, getting out, taking somebody's car, jumping out of a
## moving one and being run over.

const Driver := preload("res://tests/playtest/driver.gd")
const Course := preload("res://tests/playtest/course.gd")
const CAR := preload("res://vehicles/greybox/car.tscn")

var _d: Driver
var _course: Course
var _base: Vector3
var _crimes: Array[StringName] = []


func run(driver: Driver, course: Course) -> void:
	_d = driver
	_course = course
	_base = course.global_position + Vector3(-40.0, 0.0, 60.0)
	Events.crime_committed.connect(_on_crime)
	await _drive()
	await _jump_out()
	await _carjack()
	await _run_over()
	Events.crime_committed.disconnect(_on_crime)


func _on_crime(kind: StringName, _at: Vector3, _severity: int, _offender: Node3D) -> void:
	_crimes.append(kind)


func _spawn(offset: Vector3) -> Vehicle:
	var car: Vehicle = CAR.instantiate()
	_course.add_child(car)
	car.global_position = _base + offset + Vector3.UP * 0.3
	await _d.ticks(30)
	return car


func _view() -> Camera3D:
	return _d.tree.root.get_viewport().get_camera_3d()


func _drive() -> void:
	var player := _d.player
	var car := await _spawn(Vector3.ZERO)
	car.player_owned = true
	await _d.place(car.global_position + Vector3(-1.9, 0.0, 0.0), -PI * 0.5)
	_d.check("offers to get in", player.interaction_prompt == "Entrar", player.interaction_prompt)
	_d.check("names the right key", player.interaction_action == &"enter_vehicle")
	await _d.tap(&"enter_vehicle")
	_d.check("gets in", await _d.until(player.is_in_vehicle, 4.0), player.state_id())
	await _d.seconds(1.0)
	_d.check("the car's camera takes over", car.is_ancestor_of(_view()), _view().get_path())
	_d.check("the body does not collide inside", player.collision_layer == 0)
	var from := car.global_position
	_d.hold(&"move_forward")
	await _d.seconds(2.0)
	_d.release_all()
	_d.check("drives", car.global_position.distance_to(from) > 4.0, car.global_position - from)
	_d.check("stays in the seat", player.global_position.distance_to(car.global_position) < 2.5)
	var speed := car.linear_velocity.length()
	_d.hold(&"jump")
	await _d.seconds(1.0)
	_d.release_all()
	_d.check("brakes", car.linear_velocity.length() < speed - 0.3, car.linear_velocity.length())
	await _park(car)
	await _d.tap(&"enter_vehicle")
	_d.check("gets out", await _d.until(_is_on_foot, 3.0), player.state_id())
	await _d.seconds(0.5)
	_d.check(
		"stands beside the car", player.vehicles.gap_to(car) < 1.6, player.vehicles.gap_to(car)
	)
	_d.check("not inside of it", player.body.fits(player.global_position, 1.8))
	_d.check("own camera is back", _view() == player.camera.camera_node(), _view().get_path())
	_d.check("the car is free", not car.has_driver())
	_d.check("own car is no crime", _crimes.is_empty(), _crimes)
	car.queue_free()


## Stands the car on its wheels: the stand-in car rears up when it brakes.
func _park(car: Vehicle) -> void:
	car.linear_velocity = Vector3.ZERO
	car.angular_velocity = Vector3.ZERO
	car.global_transform = Transform3D(Basis.IDENTITY, car.global_position * Vector3(1, 0, 1))
	car.global_position.y = _base.y + 0.3
	await _d.seconds(1.0)


func _is_on_foot() -> bool:
	return not _d.player.is_in_vehicle() and _d.player.state_id() == &"ground"


func _jump_out() -> void:
	var player := _d.player
	var car := await _spawn(Vector3(20.0, 0.0, 0.0))
	await _d.place(car.global_position + Vector3(-1.9, 0.0, 0.0), 0.0)
	player.enter_vehicle(car)
	_d.hold(&"move_forward")
	await _d.until(func() -> bool: return car.linear_velocity.length() > 9.0, 6.0)
	_d.release_all()
	var health := player.health
	await _d.tap(&"enter_vehicle")
	_d.check("tumbles out of a moving car", player.state_id() == &"knock", player.state_id())
	_d.check("and it hurts", player.health < health, player.health)
	_d.check("gets up afterwards", await _d.until(_is_on_foot, 6.0), player.state_id())
	car.queue_free()
	await _d.ticks(2)


func _carjack() -> void:
	var player := _d.player
	var car := await _spawn(Vector3(40.0, 0.0, 0.0))
	var victim := Npc.create(CharacterFactory.random_profile(RandomNumberGenerator.new()))
	_course.add_child(victim)
	victim.global_position = car.global_position
	car.enter(victim)
	_crimes.clear()
	await _d.place(car.global_position + Vector3(-1.9, 0.0, 0.0), -PI * 0.5)
	_d.check("offers to take the car", player.interaction_prompt == "Tomar o veículo")
	await _d.tap(&"enter_vehicle")
	await _d.until(player.is_in_vehicle, 4.0)
	_d.check("takes the wheel", car.get_driver() == player, car.get_driver())
	_d.check("the driver is out", victim.global_position.distance_to(car.global_position) > 1.2)
	_d.check("taking it is theft", &"theft" in _crimes, _crimes)
	player.leave_vehicle()
	await _d.ticks(5)
	car.queue_free()
	victim.queue_free()
	await _d.ticks(2)


func _run_over() -> void:
	var player := _d.player
	var car := await _spawn(Vector3(60.0, 0.0, 14.0))
	await _d.place(_base + Vector3(60.0, 0.05, 0.0), 0.0)
	car.linear_velocity = Vector3(0.0, 0.0, -11.0)
	var health := player.health
	var hit := await _d.until(func() -> bool: return player.state_id() == &"knock", 3.0)
	_d.check("a car throws the player", hit, player.state_id())
	await _d.ticks(2)
	_d.check("being run over hurts", player.health < health - 8.0, player.health)
	_d.check("but is survivable", player.health > 20.0, player.health)
	_d.check("back on the feet", await _d.until(_is_on_foot, 6.0), player.state_id())
	car.queue_free()
	await _d.ticks(2)
