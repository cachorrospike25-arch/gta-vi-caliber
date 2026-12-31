extends RefCounted
## Parachute, photo camera, binoculars, sonic buoy, signal pistol, repair
## kit, energy drink, collections and people in the way.

const Driver := preload("res://tests/playtest/driver.gd")
const Course := preload("res://tests/playtest/course.gd")
const CAR := preload("res://vehicles/greybox/car.tscn")

var _d: Driver
var _course: Course
var _base: Vector3


func run(driver: Driver, course: Course) -> void:
	_d = driver
	_course = course
	_base = course.global_position + Vector3(60.0, 0.05, -60.0)
	Inventory.reset_state()
	await _parachute()
	await _camera()
	await _buoy_and_flare()
	await _repair_and_energy()
	_collection()
	await _crowd()


func _person(offset: Vector3) -> Npc:
	var npc := Npc.create(CharacterFactory.random_profile(RandomNumberGenerator.new()))
	_course.add_child(npc)
	npc.global_position = _base + offset
	return npc


func _parachute() -> void:
	var player := _d.player
	await _d.place(_base)
	Inventory.add(&"parachute")
	player.teleport(_base + Vector3(0.0, 70.0, 0.0), 0.0)
	await _d.seconds(1.2)
	await _d.tap(&"jump")
	_d.check("opens in free fall", player.state_id() == &"glide", player.state_id())
	await _d.seconds(1.5)
	_d.check("sinks slowly", absf(player.velocity.y + 3.4) < 0.8, player.velocity.y)
	_d.check("and carries forward", player.velocity.z < -6.0, player.velocity)
	_d.hold(&"move_right")
	await _d.seconds(2.0)
	_d.check("steers", angle_difference(0.0, player.facing) < -0.8, player.facing)
	# Circling keeps it over the course.
	var is_low := func() -> bool: return player.body.height_above_ground() < 6.0
	await _d.until(is_low, 30.0)
	_d.release_all()
	var landed := await _d.until(func() -> bool: return player.state_id() == &"ground", 30.0)
	_d.check("lands on its feet", landed, player.state_id())
	_d.near("unharmed", player.health, 100.0, 0.1)
	Inventory.remove(&"parachute")


func _camera() -> void:
	var player := _d.player
	Inventory.add(&"photo_camera")
	Inventory.equip(&"photo_camera")
	await _d.place(_base)
	var subject := _person(Vector3(0.0, 0.0, -8.0))
	var hidden := _person(Vector3(3.0, 0.0, -9.0))
	var local := _base - _course.global_position
	var wall := _course.box(Vector3(1.6, 3.0, 0.3), local + Vector3(3.0, 1.5, -7.0))
	await _d.seconds(0.6)
	var photos: Array[Dictionary] = []
	var keep := func(photo: Dictionary) -> void: photos.append(photo)
	player.photo_taken.connect(keep)
	_d.hold(&"aim")
	await _d.seconds(0.6)
	_d.check("looks through the lens", player.equipment.uses_lens())
	_d.check("the HUD can draw a frame", player.equipment.crosshair == &"lens")
	var wide := player.camera.current_fov()
	for _i in 4:
		await _d.tap(&"item_previous")
	await _d.seconds(0.4)
	_d.check("zooms in", player.camera.current_fov() < wide * 0.6, player.camera.current_fov())
	await _d.tap(&"fire")
	player.photo_taken.disconnect(keep)
	_d.release_all()
	if _d.check("takes a picture", photos.size() == 1, photos.size()):
		var seen: Array = photos[0]["subjects"].map(func(s: Dictionary) -> Node: return s["node"])
		_d.check("of whoever is in the frame", subject in seen, seen)
		_d.check("not of who is behind a wall", hidden not in seen, seen)
	wall.queue_free()
	subject.queue_free()
	hidden.queue_free()
	await _d.ticks(2)


func _buoy_and_flare() -> void:
	var player := _d.player
	Inventory.add(&"sonic_buoy")
	Inventory.equip(&"sonic_buoy")
	await _d.place(_base)
	var npc := _person(Vector3(0.0, 0.0, -11.0))
	await _d.seconds(0.6)
	player.camera.look(0.0, 0.05)
	await _d.tap(&"fire", 12)
	var stunned := func() -> bool: return npc.behaviour in [&"scripted", &"held"]
	_d.check("a sonic buoy stuns", await _d.until(stunned, 5.0), npc.behaviour)
	_d.check("without hurting", npc.health == 100.0, npc.health)
	var free := func() -> bool: return not npc.behaviour in [&"scripted", &"held"]
	_d.check("for a while only", await _d.until(free, 12.0), npc.behaviour)
	npc.queue_free()
	Inventory.add(&"vagalume")
	Inventory.add(&"ammo_flare", 3)
	Inventory.equip(&"vagalume")
	await _d.seconds(0.6)
	player.camera.look(0.0, 0.5)
	await _d.tap(&"fire")
	await _d.ticks(20)
	var lights := _course.find_children("*", "FlareLight", true, false)
	_d.check("a flare lights up the sky", lights.size() == 1, lights.size())
	Inventory.equip(&"")
	await _d.seconds(0.6)


func _repair_and_energy() -> void:
	var player := _d.player
	var car: Vehicle = CAR.instantiate()
	_course.add_child(car)
	car.global_position = _base + Vector3(0.0, 0.3, -3.0)
	await _d.place(_base)
	await _d.seconds(1.0)
	car.apply_damage(60.0, {"kind": &"shot"})
	var before := car.health
	Inventory.add(&"repair_kit")
	_d.check("repairs the car beside", Inventory.use(&"repair_kit"))
	_d.check("which is better now", car.health > before, car.health - before)
	_d.check("and uses the kit up", not Inventory.has(&"repair_kit"))
	car.queue_free()
	Inventory.add(&"energy_drink")
	Inventory.use(&"energy_drink")
	player.vitals.stamina = 30.0
	_d.hold(&"sprint")
	_d.hold(&"move_back")
	await _d.seconds(1.5)
	_d.release_all()
	_d.check("runs without tiring", player.vitals.stamina >= 30.0, player.vitals.stamina)
	player.vitals.boost_left = 0.0


func _collection() -> void:
	var size: int = ItemDb.get_item(&"radio_tape").data["set"]
	var cash := Economy.cash
	Inventory.add(&"radio_tape", 3)
	_d.check("given pieces do not count", int(Inventory.discovered.get(&"radio_tape", 0)) == 0)
	for index in size + 2:
		var tape := ItemPickup.place(&"radio_tape", 1, StringName("test_tape_%d" % index))
		_course.add_child(tape)
		tape.collect(null)
	var reward: int = ItemDb.get_item(&"radio_tape").data["reward"]
	_d.check("a full set pays once", Economy.cash - cash == reward, Economy.cash - cash)
	Inventory.reset_state()


func _crowd() -> void:
	var player := _d.player
	await _d.place(_base)
	var npc := _person(Vector3(0.05, 0.0, -2.5))
	_d.hold(&"move_forward")
	var closest := 10.0
	for _i in 80:
		await _d.ticks(1)
		closest = minf(closest, player.global_position.distance_to(npc.global_position))
	_d.release_all()
	_d.check("does not walk through people", closest > 0.5, closest)
	_d.check("but gets past them", player.global_position.z < _base.z - 3.0)
	_d.check("they give way", npc.global_position.distance_to(_base + Vector3(0.05, 0, -2.5)) > 0.2)
	npc.queue_free()
	await _d.ticks(2)
