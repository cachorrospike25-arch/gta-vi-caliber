extends RefCounted
## Aim, fire, reload, fists, tools, guard, throwables, net, pulse.

const Driver := preload("res://tests/playtest/driver.gd")
const Course := preload("res://tests/playtest/course.gd")
const CAR := preload("res://vehicles/greybox/car.tscn")

var _d: Driver
var _course: Course
var _base: Vector3
var _crimes: Array[StringName] = []
var _markers: Array[StringName] = []
var _dangers: int = 0


func run(driver: Driver, course: Course) -> void:
	_d = driver
	_course = course
	_base = course.global_position + Vector3(-60.0, 0.05, -40.0)
	Events.crime_committed.connect(_on_crime)
	Events.danger_raised.connect(_on_danger)
	_d.player.equipment.hit_marker.connect(_on_marker)
	await _shoot()
	await _reload()
	await _falloff_and_cover()
	await _melee()
	await _guard()
	await _throw()
	await _gadgets()
	Events.crime_committed.disconnect(_on_crime)
	Events.danger_raised.disconnect(_on_danger)


func _on_crime(kind: StringName, _at: Vector3, _severity: int, _offender: Node3D) -> void:
	_crimes.append(kind)


func _on_danger(_at: Vector3, _radius: float, _intensity: float) -> void:
	_dangers += 1


func _on_marker(kind: StringName) -> void:
	_markers.append(kind)


func _person(offset: Vector3) -> Npc:
	var npc := Npc.create(CharacterFactory.random_profile(RandomNumberGenerator.new()))
	_course.add_child(npc)
	npc.global_position = _base + offset
	npc.set_scripted(true)
	return npc


## Turns the view until the middle of the screen is on a point.
func _aim_at(point: Vector3) -> void:
	for _i in 20:
		var to := point - _d.player.camera.eye()
		var pitch := atan2(to.y, Vector2(to.x, to.z).length())
		_d.player.camera.look(PlayerMotion.yaw_of(to), pitch)
		await _d.ticks(1)


func _equip(id: StringName) -> void:
	Inventory.add(id)
	Inventory.equip(id)
	await _d.seconds(0.6)


func _shoot() -> void:
	var player := _d.player
	var npc := _person(Vector3(0.0, 0.0, -10.0))
	Inventory.add(&"ammo_light", 60)
	await _equip(&"maresia")
	await _d.place(_base)
	_d.check("starts with a loaded clip", player.equipment.clip == 12, player.equipment.clip)
	_d.hold(&"aim")
	await _d.seconds(0.5)
	_d.check(
		"aiming narrows the view", player.camera.current_fov() < 68.0, player.camera.current_fov()
	)
	_d.check(
		"shows a crosshair", player.equipment.crosshair == &"cross", player.equipment.crosshair
	)
	await _aim_at(npc.global_position + Vector3.UP * 1.1)
	_d.check("knows who is in the sight", player.equipment.target == npc, player.equipment.target)
	_d.near("body faces the target", angle_difference(player.facing, player.camera.yaw), 0.0, 0.08)
	var health := npc.health
	await _d.tap(&"fire")
	_d.near("one shot, normal damage", health - npc.health, 21.0, 0.5)
	_d.check("uses one charge", player.equipment.clip == 11, player.equipment.clip)
	_d.check("tells the HUD", &"hit" in _markers, _markers)
	_d.check("scares people", _dangers > 0)
	_d.check("shooting near people is a crime", &"shooting" in _crimes, _crimes)
	# Shots scatter by design: a miss beside the head may be repeated.
	health = npc.health
	for _try in 4:
		await _aim_at(npc.global_position + Vector3.UP * 1.66 * npc.profile.height)
		await _d.tap(&"fire")
		if npc.health < health:
			break
	_d.near("a high hit counts more", health - npc.health, 21.0 * 1.6, 0.6)
	# Recoil lifts the view, so keep putting it back on the target.
	while npc.behaviour != &"downed" and player.equipment.clip > 0:
		await _aim_at(npc.global_position + Vector3.UP * 1.1)
		await _d.tap(&"fire")
	_d.check("target goes down", npc.behaviour == &"downed", npc.health)
	_d.check("and the HUD knows", &"down" in _markers, _markers)
	_d.release_all()
	npc.queue_free()


func _reload() -> void:
	var player := _d.player
	var clip := player.equipment.clip
	var loose := Inventory.count(&"ammo_light")
	await _d.tap(&"reload")
	_d.check("reloads", player.equipment.is_reloading())
	_d.check("not yet full", player.equipment.clip == clip)
	await _d.seconds(1.6)
	_d.check("clip is full again", player.equipment.clip == 12, player.equipment.clip)
	_d.check("loose ammunition went in", Inventory.count(&"ammo_light") == loose - (12 - clip))
	# Hold the trigger on an automatic: rate and climb.
	Inventory.add(&"ammo_stream", 72)
	await _equip(&"correnteza")
	await _d.place(_base)
	var pitch := player.camera.pitch
	_d.hold(&"aim")
	await _d.seconds(0.4)
	_d.hold(&"fire")
	await _d.seconds(1.0)
	_d.check("bloom widens the cone", player.equipment.spread > 1.4, player.equipment.spread)
	_d.release_all()
	_d.near("fires at its own rate", 36 - player.equipment.clip, 11.0, 1.0)
	_d.check("the view climbs", player.camera.pitch > pitch + 0.01, player.camera.pitch - pitch)
	await _d.seconds(1.2)
	_d.check(
		"and the cone settles",
		player.equipment._ranged.bloom < 0.05,
		player.equipment._ranged.bloom
	)


func _falloff_and_cover() -> void:
	var player := _d.player
	var far := _person(Vector3(0.0, 0.0, -60.0))
	await _d.ticks(3)
	var from := player.global_position + Vector3.UP * 1.5
	var to := (far.global_position + Vector3.UP * 1.0 - from).normalized()
	Hitscan.fire(player, from, to, 70.0, 21.0, {"weapon": &"maresia"})
	_d.near("far shots are weaker", 100.0 - far.health, 21.0 * 0.45, 0.5)
	var wall := _course.box(
		Vector3(4.0, 3.0, 0.4),
		far.global_position - _course.global_position + Vector3(0.0, 1.5, 3.0)
	)
	await _d.ticks(3)
	var health := far.health
	Hitscan.fire(player, from, to, 70.0, 21.0, {"weapon": &"maresia"})
	_d.near("walls protect", far.health, health, 0.01)
	wall.queue_free()
	far.queue_free()


func _melee() -> void:
	var player := _d.player
	_crimes.clear()
	await _d.seconds(1.3)
	var npc := _person(Vector3(0.0, 0.0, -1.5))
	Inventory.equip(&"")
	await _d.place(_base)
	await _d.seconds(0.6)
	await _d.tap(&"fire")
	await _d.seconds(0.4)
	_d.near("a punch lands", 100.0 - npc.health, 10.0, 0.1)
	_d.check("hitting people is a crime", &"assault" in _crimes, _crimes)
	var health := npc.health
	await _d.tap(&"fire")
	await _d.seconds(0.38)
	await _d.tap(&"fire")
	await _d.seconds(0.5)
	_d.check("a chain hits harder", health - npc.health > 22.0, health - npc.health)
	await _equip(&"wrench")
	npc.health = 100.0
	_d.hold(&"fire")
	await _d.seconds(0.45)
	_d.release_all()
	await _d.seconds(0.6)
	_d.near("holding makes a heavy blow", 100.0 - npc.health, 40.0, 0.1)
	npc.queue_free()
	await _equip(&"maresia")
	npc = _person(Vector3(0.0, 0.0, -1.4))
	await _d.place(_base)
	await _d.tap(&"melee")
	await _d.seconds(0.6)
	_d.check("shoves with a launcher in hand", npc.health < 100.0, npc.health)
	npc.queue_free()


func _guard() -> void:
	var player := _d.player
	await _equip(&"wrench")
	await _d.place(_base)
	_d.hold(&"aim")
	await _d.seconds(0.6)
	_d.check("raises a guard", player.equipment.is_guarding())
	var from_front := {"kind": &"melee", "direction": Vector3.BACK}
	player.apply_damage(30.0, from_front)
	_d.near("a guard takes most of it", 100.0 - player.health, 6.0, 0.1)
	player.apply_damage(30.0, {"kind": &"melee", "direction": Vector3.FORWARD})
	_d.near("but not from behind", 100.0 - player.health, 36.0, 0.1)
	_d.hold(&"move_left")
	await _d.ticks(3)
	await _d.tap(&"jump")
	_d.check("dodges sideways", player.state_id() == &"dodge", player.state_id())
	var health := player.health
	player.apply_damage(30.0, from_front)
	_d.near("nothing hits mid-dodge", player.health, health, 0.01)
	_d.release_all()
	await _d.seconds(0.8)
	player.vitals.revive()


func _throw() -> void:
	var player := _d.player
	Inventory.add(&"smoke_can", 2)
	await _equip(&"smoke_can")
	var had := Inventory.count(&"smoke_can")
	await _d.place(_base)
	_d.hold(&"aim")
	_d.hold(&"fire")
	await _d.seconds(0.4)
	_d.check("shows the arc", player.equipment.crosshair == &"throw", player.equipment.crosshair)
	_d.check("still in the hand", Inventory.count(&"smoke_can") == had)
	_d.release(&"fire")
	await _d.ticks(3)
	_d.release_all()
	_d.check("throws it", Inventory.count(&"smoke_can") == had - 1, Inventory.count(&"smoke_can"))
	await _d.seconds(3.0)
	var clouds := _d.tree.get_nodes_in_group("smoke_clouds")
	if not _d.check("smoke comes out", clouds.size() == 1, clouds.size()):
		return
	var middle: Vector3 = (clouds[0] as Node3D).global_position + Vector3.UP
	_d.check("a few metres ahead", middle.z < _base.z - 5.0, middle - _base)
	var a := middle + Vector3(9.0, 0.0, 0.0)
	var b := middle - Vector3(9.0, 0.0, 0.0)
	_d.check("nobody sees through it", not Hitscan.is_clear(a, b, player.get_world_3d()))
	clouds[0].queue_free()


func _gadgets() -> void:
	var player := _d.player
	Inventory.add(&"ammo_net", 2)
	await _equip(&"tarrafa")
	var npc := _person(Vector3(0.0, 0.0, -9.0))
	npc.set_scripted(false)
	await _d.place(_base)
	_d.hold(&"aim")
	await _d.seconds(0.4)
	await _aim_at(npc.global_position + Vector3.UP * 1.5)
	await _d.tap(&"fire")
	await _d.seconds(1.2)
	_d.check("the net holds somebody", npc.behaviour != &"wander", npc.behaviour)
	_d.check("without hurting much", npc.health > 90.0, npc.health)
	_d.release_all()
	npc.queue_free()
	var car: Vehicle = CAR.instantiate()
	_course.add_child(car)
	car.global_position = _base + Vector3(0.0, 0.4, -12.0)
	Inventory.remove(&"correnteza")
	Inventory.remove(&"tarrafa")
	Inventory.add(&"ammo_pulse", 2)
	await _equip(&"enguia")
	await _d.place(_base)
	_d.hold(&"aim")
	await _d.seconds(0.4)
	await _aim_at(car.global_position + Vector3.UP * 0.5)
	await _d.tap(&"fire")
	await _d.ticks(3)
	var stalled := car.has_node(^"EngineStall") or bool(car.get(&"is_stalled"))
	_d.check("the pulse kills an engine", stalled)
	_d.check("vehicle hits are marked", &"vehicle" in _markers, _markers)
	_d.release_all()
	car.queue_free()
	Inventory.reset_state()
	await _d.seconds(0.6)
	_d.check("empty hands after a reset", player.equipment.current == &"", player.equipment.current)
