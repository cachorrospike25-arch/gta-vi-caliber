extends RefCounted
## The view: never inside a wall or under the floor, shoulder swap, aiming,
## looking back, first person, and gliding out of a vehicle.

const Driver := preload("res://tests/playtest/driver.gd")
const Course := preload("res://tests/playtest/course.gd")
const CAR := preload("res://vehicles/greybox/car.tscn")

var _d: Driver
var _course: Course
var _base: Vector3


func run(driver: Driver, course: Course) -> void:
	_d = driver
	_course = course
	_base = course.global_position + Vector3(60.0, 0.05, 60.0)
	await _walls()
	await _wild_views()
	await _shoulders()
	await _look_back()
	await _first_person()
	await _hand_off()


func _camera() -> OrbitCamera:
	return _d.player.camera


## Is a small ball at the lens free of the world?
func _is_clear(at: Vector3, radius: float = 0.1) -> bool:
	var query := PhysicsShapeQueryParameters3D.new()
	var ball := SphereShape3D.new()
	ball.radius = radius
	query.shape = ball
	query.transform.origin = at
	query.collision_mask = Layers.WORLD
	return _course.get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty()


## Position of the lens relative to the player, in the view's own axes.
func _offset() -> Vector3:
	var basis := Basis(Vector3.UP, _camera().yaw)
	return basis.inverse() * (_camera().eye() - _d.player.global_position)


func _walls() -> void:
	await _d.place(_base)
	await _d.seconds(0.6)
	_d.near("open space: full distance", _offset().z, 3.3, 0.25)
	var wall := _course.box(Vector3(8.0, 4.0, 0.3), _base - _course.position + Vector3(0, 2, 1.2))
	await _d.ticks(4)
	_d.check("a wall behind pulls it in", _offset().z < 1.1, _offset())
	_d.check("and it stays outside", _is_clear(_camera().eye()), _camera().eye())
	wall.queue_free()
	await _d.ticks(2)
	var just_after := _offset().z
	await _d.seconds(1.2)
	_d.check("it returns softly", just_after < 2.4 and _offset().z > 3.0, just_after)
	_camera().look(0.0, 1.1)
	await _d.seconds(0.6)
	var height := _camera().eye().y - _base.y
	_d.check("looking up stays above the floor", height > 0.08, height)
	_d.check("and looks up", _camera().forward().y > 0.8, _camera().forward())


## Runs around a corner while the view spins, checking every tick.
func _wild_views() -> void:
	var at := _base - _course.position
	var boxes: Array[StaticBody3D] = [
		_course.box(Vector3(6.0, 3.0, 0.3), at + Vector3(0.0, 1.5, -3.0)),
		_course.box(Vector3(0.3, 3.0, 6.0), at + Vector3(3.0, 1.5, 0.0)),
		_course.box(Vector3(6.0, 0.3, 6.0), at + Vector3(0.0, 2.6, 0.0)),
	]
	await _d.place(_base)
	var random := RandomNumberGenerator.new()
	random.seed = 21
	var bad := 0
	var actions: Array[StringName] = [&"move_forward", &"move_left", &"move_right", &"move_back"]
	for turn in 24:
		_d.release_all()
		_d.hold(actions[turn % 4])
		var yaw := random.randf_range(-PI, PI)
		var pitch := random.randf_range(-1.3, 1.1)
		for _i in 20:
			var view := _camera()
			view.look(lerp_angle(view.yaw, yaw, 0.2), lerpf(view.pitch, pitch, 0.2))
			await _d.ticks(1)
			if not _is_clear(view.eye()):
				bad += 1
		if _d.player.global_position.distance_to(_base) > 2.5:
			_d.player.teleport(_base, yaw)
	_d.release_all()
	_d.check("never inside a wall or ceiling", bad == 0, "%d of 480 ticks" % bad)
	for box in boxes:
		box.queue_free()
	await _d.ticks(2)


func _shoulders() -> void:
	Inventory.add(&"maresia")
	Inventory.equip(&"maresia")
	await _d.place(_base)
	await _d.seconds(0.8)
	var wide := _offset().z
	var fov := _camera().current_fov()
	_d.hold(&"aim")
	await _d.seconds(0.6)
	var right := _offset()
	_d.check("aiming moves in", right.z < wide - 1.2, right)
	_d.check("and narrows the view", _camera().current_fov() < fov - 8.0, _camera().current_fov())
	_d.check("over the right shoulder", right.x > 0.35, right)
	await _d.tap(&"look_behind")
	await _d.seconds(0.6)
	_d.check("swaps to the left one", _offset().x < -0.35, _offset())
	await _d.tap(&"look_behind")
	await _d.seconds(0.6)
	_d.check("and back", _offset().x > 0.35, _offset())
	_d.release_all()
	await _d.seconds(0.6)


func _look_back() -> void:
	var ahead := _camera().forward()
	_d.hold(&"look_behind")
	await _d.ticks(4)
	_d.check("looks behind while held", _camera().forward().dot(ahead) < -0.7)
	_d.release_all()
	await _d.ticks(4)
	_d.check("and ahead again", _camera().forward().dot(ahead) > 0.95)


func _first_person() -> void:
	var player := _d.player
	await _d.tap(&"camera_mode")
	await _d.seconds(0.5)
	var gap := _camera().eye().distance_to(player.eye_position())
	_d.check("first person sees from the eyes", gap < 0.3, gap)
	_d.check("with the item in view", player.equipment.view.is_showing())
	await _d.tap(&"camera_mode")
	await _d.seconds(0.6)
	_d.check("and steps out again", _offset().z > 3.0, _offset())
	_d.check("where it is hidden", not player.equipment.view.is_showing())
	Inventory.equip(&"")
	await _d.seconds(0.5)


## The largest jump of the picture between two ticks while getting out.
func _hand_off() -> void:
	var player := _d.player
	var car: Vehicle = CAR.instantiate()
	_course.add_child(car)
	car.global_position = _base + Vector3(12.0, 0.3, 0.0)
	car.rotation.y = 1.2
	await _d.place(car.global_position + Vector3(0.0, 0.0, 2.5))
	player.enter_vehicle(car)
	await _d.seconds(1.0)
	var root := _course.get_viewport()
	var before := root.get_camera_3d().global_transform
	var heading := PlayerMotion.yaw_of(-before.basis.z)
	player.leave_vehicle()
	var jump := 0.0
	for _i in 45:
		await _d.ticks(1)
		var now := root.get_camera_3d().global_transform
		jump = maxf(jump, now.origin.distance_to(before.origin))
		before = now
	_d.measure("leaving a car: view step m", jump)
	_d.check("glides out of the car's view", jump < 0.6, jump)
	_d.near("keeps the heading", angle_difference(heading, _camera().yaw), 0.0, 0.05)
	car.queue_free()
	await _d.ticks(2)
