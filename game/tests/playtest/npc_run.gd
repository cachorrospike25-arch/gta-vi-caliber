extends RefCounted
## Armed people against the player: sight, bursts, reload, holding fire,
## cover, blows, being stunned, going down.

const Driver := preload("res://tests/playtest/driver.gd")
const Course := preload("res://tests/playtest/course.gd")

var _d: Driver
var _course: Course
var _base: Vector3


func run(driver: Driver, course: Course) -> void:
	_d = driver
	_course = course
	_base = course.global_position + Vector3(20.0, 0.05, -60.0)
	Inventory.reset_state()
	await _shoots()
	await _walls_and_people()
	await _cover()
	await _stunned_and_down()
	await _brawler()
	_d.player.vitals.revive()


func _person(offset: Vector3) -> Npc:
	var npc := Npc.create(CharacterFactory.random_profile(RandomNumberGenerator.new()))
	_course.add_child(npc)
	npc.global_position = _base + offset
	npc.set_scripted(true)
	return npc


func _shoots() -> void:
	var player := _d.player
	await _d.place(_base)
	var npc := _person(Vector3(0.0, 0.0, -11.0))
	var gun := NpcCombat.attach(npc, &"maresia", 0.6)
	var hits: Array[Dictionary] = []
	gun.fired.connect(func(hit: Dictionary) -> void: hits.append(hit))
	var reloads: Array[int] = []
	gun.reloading.connect(func() -> void: reloads.append(1))
	gun.engage(player)
	await _d.seconds(0.45)
	_d.check("needs a moment to react", hits.is_empty() and player.health == 100.0, hits.size())
	var forward := -npc.global_basis.z
	await _d.seconds(0.5)
	forward = -npc.global_basis.z
	_d.check("turns to the player", forward.dot(Vector3.BACK) > 0.95, forward)
	_d.check("sees the player", gun.can_see_target())
	await _d.seconds(4.0)
	_d.check("fires in bursts", hits.size() >= 4 and hits.size() <= 14, hits.size())
	var missed := func(hit: Dictionary) -> bool: return float(hit.get("damage", 0.0)) <= 0.0
	var lost := 0.0
	for _i in 150:
		await _d.seconds(0.5)
		lost += 100.0 - player.health
		player.vitals.revive()
		# It stops when the player goes down; the fight starts again.
		gun.engage(player)
		if lost > 0.0 and not reloads.is_empty() and hits.any(missed):
			break
	_d.check("hits sometimes", lost > 0.0, lost)
	_d.check("has to reload", not reloads.is_empty(), gun.clip)
	_d.check("misses too", hits.any(missed), hits.size())
	npc.queue_free()
	await _d.ticks(2)


func _walls_and_people() -> void:
	var player := _d.player
	await _d.place(_base)
	var npc := _person(Vector3(0.0, 0.0, -11.0))
	var gun := NpcCombat.attach(npc, &"correnteza", 0.9)
	var wall := _course.box(
		Vector3(5.0, 3.0, 0.3), _base - _course.global_position + Vector3(0.0, 1.5, -5.0)
	)
	await _d.ticks(3)
	gun.engage(player)
	await _d.seconds(2.5)
	_d.check("does not see through a wall", not gun.can_see_target() and gun.clip == 36, gun.clip)
	wall.queue_free()
	var bystander := _person(Vector3(0.0, 0.0, -6.0))
	await _d.seconds(2.5)
	_d.check("holds fire with somebody in the line", gun.clip == 36, gun.clip)
	bystander.queue_free()
	await _d.seconds(1.5)
	_d.check("fires when the line is free", gun.clip < 36, gun.clip)
	player.vitals.revive()
	Payloads.smoke(_base + Vector3(0.0, 0.0, -5.5), player)
	await _d.seconds(2.5)
	_d.check("smoke hides the player", not gun.can_see_target())
	gun.disengage()
	for cloud in _d.tree.get_nodes_in_group("smoke_clouds"):
		cloud.queue_free()
	npc.queue_free()
	await _d.ticks(2)


func _cover() -> void:
	var player := _d.player
	await _d.place(_base)
	var npc := _person(Vector3(0.0, 0.0, -14.0))
	var gun := NpcCombat.attach(npc, &"maresia", 0.5)
	gun.engage(player)
	_d.check("no cover on an empty field", gun.find_cover(8.0) == Vector3.INF)
	var local := _base - _course.global_position
	var wall := _course.box(Vector3(3.0, 1.2, 0.4), local + Vector3(3.0, 0.6, -13.0))
	await _d.ticks(3)
	var spot := gun.find_cover(8.0)
	if _d.check("finds cover behind a low wall", spot != Vector3.INF, spot):
		var eye := player.global_position + Vector3.UP * 1.55
		var world := npc.get_world_3d()
		var low := Hitscan.is_clear(spot + Vector3.UP * 0.85, eye, world, [player.get_rid()])
		var high := Hitscan.is_clear(spot + Vector3.UP * 1.55, eye, world, [player.get_rid()])
		_d.check("hidden when crouched", not low, spot - _base)
		_d.check("able to fire when standing", high, spot - _base)
	wall.queue_free()
	npc.queue_free()
	await _d.ticks(2)


func _stunned_and_down() -> void:
	var player := _d.player
	await _d.place(_base)
	var npc := _person(Vector3(0.0, 0.0, -9.0))
	var gun := NpcCombat.attach(npc, &"maresia", 1.0)
	gun.engage(player)
	await _d.seconds(1.5)
	Payloads.stun(npc, 3.0)
	var clip := gun.clip
	await _d.seconds(2.5)
	_d.check("a stunned person stops shooting", gun.clip == clip and gun.is_stunned(), gun.clip)
	await _d.seconds(2.5)
	_d.check("and starts again", gun.clip != clip, gun.clip)
	player.vitals.revive()
	npc.apply_damage(500.0, {"source": player, "kind": &"shot"})
	await _d.ticks(3)
	_d.check("stops when down", gun.target == null)
	var left := _d.tree.get_nodes_in_group("auto_pickups")
	_d.check("leaves ammunition behind", left.size() >= 1 or _ammo_near(npc), left.size())
	npc.queue_free()
	await _d.ticks(2)


func _ammo_near(npc: Npc) -> bool:
	for node in npc.get_parent().get_children():
		if node is ItemPickup and (node as ItemPickup).item_id == &"ammo_light":
			return (node as ItemPickup).global_position.distance_to(npc.global_position) < 3.0
	return false


func _brawler() -> void:
	var player := _d.player
	await _d.place(_base)
	var npc := _person(Vector3(0.0, 0.0, -1.1))
	var fists := NpcCombat.attach(npc, &"", 0.8)
	_d.check("bare hands want to be close", fists.is_melee() and fists.wanted_distance() < 1.5)
	fists.engage(player)
	var struck := await _d.until(func() -> bool: return player.health < 100.0, 4.0)
	_d.check("lands a blow", struck, player.health)
	player.vitals.revive()
	Inventory.add(&"wrench")
	Inventory.equip(&"wrench")
	await _d.seconds(0.6)
	player.vitals.revive()
	player.camera.look(0.0, 0.0)
	_d.hold(&"aim")
	await _d.seconds(4.0)
	_d.check("a guard stops most of it", player.health > 90.0, player.health)
	_d.release_all()
	npc.queue_free()
	Inventory.reset_state()
	await _d.seconds(0.6)
