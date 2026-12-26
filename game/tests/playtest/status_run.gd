extends RefCounted
## Locked cars, signals for the HUD, regeneration, gamepad help, wardrobe.

const Driver := preload("res://tests/playtest/driver.gd")
const Course := preload("res://tests/playtest/course.gd")
const LOCKED_CAR := preload("res://tests/playtest/locked_car.tscn")

var _d: Driver
var _course: Course
var _base: Vector3


func run(driver: Driver, course: Course) -> void:
	_d = driver
	_course = course
	_base = course.global_position + Vector3(-60.0, 0.05, -60.0)
	Inventory.reset_state()
	await _locked_car(true)
	await _locked_car(false)
	await _signals()
	await _gamepad()
	await _wardrobe()


func _locked_car(with_pick: bool) -> void:
	var player := _d.player
	var car: Vehicle = LOCKED_CAR.instantiate()
	_course.add_child(car)
	car.global_position = _base + Vector3(-1.9, 0.3, 0.0)
	await _d.place(_base)
	await _d.seconds(1.0)
	var crimes: Array[StringName] = []
	var note := func(kind: StringName, _at: Vector3, _s: int, _by: Node3D) -> void:
		crimes.append(kind)
	Events.crime_committed.connect(note)
	Inventory.reset_state()
	var how := "with a pick" if with_pick else "by force"
	if with_pick:
		Inventory.add(&"lockpick")
	await _d.ticks(20)
	var wanted := "Abrir com a gazua" if with_pick else "Forçar a porta"
	_d.check("%s: says how" % how, player.interaction_prompt == wanted, player.interaction_prompt)
	await _d.tap(&"enter_vehicle")
	# First the walk to the door, then the work on the lock.
	var works := await _d.until(func() -> bool: return player.action_progress > 0.1, 3.0)
	_d.check("%s: takes time" % how, works and player.vehicle == null, player.action_progress)
	var inside := await _d.until(func() -> bool: return player.vehicle == car, 6.0)
	_d.check("%s: opens" % how, inside and car.get(&"locked") == false)
	var is_loud := &"vandalism" in crimes
	_d.check("%s: noise" % how, is_loud != with_pick, crimes)
	Events.crime_committed.disconnect(note)
	player.leave_vehicle()
	await _d.until(func() -> bool: return player.state_id() == &"ground", 4.0)
	car.queue_free()
	await _d.ticks(2)


func _signals() -> void:
	var player := _d.player
	await _d.place(_base)
	player.camera.look(0.0, 0.0)
	var angles: Array[float] = []
	var note := func(_amount: float, angle: float) -> void: angles.append(angle)
	player.damaged.connect(note)
	for offset: Vector3 in [Vector3.FORWARD, Vector3.RIGHT, Vector3.BACK]:
		player.apply_damage(1.0, {"kind": &"shot", "direction": -offset})
	player.damaged.disconnect(note)
	_d.near("ahead is 0", angles[0], 0.0, 0.05)
	_d.near("right is a quarter turn", angles[1], PI * 0.5, 0.05)
	_d.near("behind is half a turn", absf(angles[2]), PI, 0.05)
	var strengths: Array[float] = []
	var watch := func(strength: float) -> void: strengths.append(strength)
	player.low_health_changed.connect(watch)
	player.apply_damage(player.health - 10.0, {"kind": &"shot"})
	await _d.ticks(2)
	_d.check("warns about low health", not strengths.is_empty() and strengths[-1] > 0.5, strengths)
	await _d.seconds(3.0)
	_d.near("no quick recovery", player.health, 10.0, 0.1)
	await _d.seconds(14.0)
	_d.near("recovers a third by itself", player.health, player.max_health / 3.0, 0.5)
	player.vitals.revive()
	await _d.ticks(2)
	_d.near("and the warning ends", strengths[-1], 0.0, 0.01)
	player.low_health_changed.disconnect(watch)


## The stick must slow down over a target and follow it a little, and the
## mouse must never be touched.
func _gamepad() -> void:
	var player := _d.player
	Inventory.add(&"maresia")
	Inventory.equip(&"maresia")
	await _d.place(_base)
	var npc := Npc.create(CharacterFactory.random_profile(RandomNumberGenerator.new()))
	_course.add_child(npc)
	npc.global_position = _base + Vector3(0.0, 0.0, -14.0)
	_d.hold(&"aim")
	await _d.seconds(0.8)
	_aim_at(npc, 0.02)
	await _d.ticks(12)
	_d.near("no help for the mouse", player.equipment.aim_friction(), 1.0, 0.001)
	player.camera.using_pad = true
	await _d.ticks(12)
	_d.check("the stick slows over a target", player.equipment.aim_friction() < 0.6)
	var before := _angle_to(npc)
	_d.hold(&"move_right")
	await _d.seconds(0.6)
	_d.release(&"move_right")
	var helped := _angle_to(npc)
	npc.global_position += Vector3.RIGHT * 30.0
	await _d.ticks(12)
	_d.near("full speed elsewhere", player.equipment.aim_friction(), 1.0, 0.001)
	player.camera.using_pad = false
	npc.global_position = _base + Vector3(0.0, 0.0, -14.0)
	await _d.place(_base)
	_d.hold(&"aim")
	await _d.seconds(0.8)
	_aim_at(npc, 0.02)
	_d.hold(&"move_right")
	await _d.seconds(0.6)
	_d.release_all()
	var alone := _angle_to(npc)
	_d.check("the view follows a little", helped < alone * 0.95, [before, helped, alone])
	npc.queue_free()
	Inventory.reset_state()
	await _d.seconds(0.6)


func _aim_at(npc: Npc, off: float) -> void:
	var camera := _d.player.camera
	for _i in 4:
		var to := npc.global_position + Vector3.UP * 1.25 - camera.eye()
		var flat := Vector2(to.x, to.z).length()
		camera.look(atan2(-to.x, -to.z) + off, atan2(to.y, flat))


func _angle_to(npc: Npc) -> float:
	var camera := _d.player.camera
	var to := npc.global_position + Vector3.UP * 1.25 - camera.eye()
	return absf(angle_difference(camera.yaw, atan2(-to.x, -to.z)))


func _wardrobe() -> void:
	var player := _d.player
	var old := player.profile
	var before := player.visual.rig
	var told: Array[Dictionary] = []
	var note := func(outfit: Dictionary) -> void: told.append(outfit)
	Events.outfit_changed.connect(note)
	var changed := CharacterProfile.from_dict(old.to_dict())
	changed.outfit = {"top": "raincoat", "bottom": "work_trousers"}
	player.set_profile(changed)
	await _d.ticks(3)
	Events.outfit_changed.disconnect(note)
	_d.check("tells the others about new clothes", told.size() == 1 and told[0] == changed.outfit)
	_d.check("the body wears them", player.visual.rig.profile.outfit == changed.outfit)
	_d.check("one body only", player.visual.rig == before or not is_instance_valid(before))
	var saved := player.save_data()
	player.set_profile(old)
	player.load_data(saved)
	await _d.ticks(3)
	_d.check("clothes are saved", player.profile.outfit == changed.outfit, player.profile.outfit)
	player.set_profile(old)
	await _d.ticks(2)
