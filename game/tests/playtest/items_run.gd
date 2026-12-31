extends RefCounted
## Picking up, weight, quick slots, eating, armour, tools, dropping, loot.

const Driver := preload("res://tests/playtest/driver.gd")
const Course := preload("res://tests/playtest/course.gd")

var _d: Driver
var _course: Course
var _base: Vector3


func run(driver: Driver, course: Course) -> void:
	_d = driver
	_course = course
	_base = course.global_position + Vector3(-60.0, 0.05, 20.0)
	Inventory.reset_state()
	await _pick_up()
	await _quick_slots()
	await _consume()
	await _limits()
	await _containers()


func _lay(id: StringName, amount: int, offset: Vector3) -> ItemPickup:
	var pickup := ItemPickup.place(id, amount)
	_course.add_child(pickup)
	pickup.global_position = _base + offset
	return pickup


func _pick_up() -> void:
	var player := _d.player
	await _d.place(_base)
	var had := Inventory.count(&"bandage")
	var pickup := _lay(&"bandage", 2, Vector3(0.0, 0.0, -1.1))
	await _d.ticks(12)
	_d.check("offers the item", "Atadura" in player.interaction_prompt, player.interaction_prompt)
	await _d.tap(&"interact")
	_d.check("item is in the bag", Inventory.count(&"bandage") == had + 2, Inventory.items)
	await _d.seconds(0.5)
	_d.check("and gone from the street", not is_instance_valid(pickup))
	_d.check("prompt is gone too", player.interaction_prompt == "", player.interaction_prompt)
	_lay(&"ammo_light", 24, Vector3(0.0, 0.0, -4.0))
	_d.hold(&"move_forward")
	await _d.seconds(1.4)
	_d.release_all()
	_d.check("ammunition is taken in passing", Inventory.count(&"ammo_light") == 24)


func _quick_slots() -> void:
	var player := _d.player
	Inventory.add(&"wrench")
	Inventory.add(&"maresia")
	Inventory.assign_slot(0, &"wrench")
	Inventory.assign_slot(1, &"maresia")
	await _d.tap(&"slot_2")
	await _d.seconds(0.6)
	_d.check("a slot key takes the item out", player.equipment.current == &"maresia")
	_d.check("the hand holds a model", player.equipment.muzzle_position() != Vector3.ZERO)
	await _d.tap(&"slot_1")
	await _d.seconds(0.6)
	_d.check("another key swaps", player.equipment.current == &"wrench", player.equipment.current)
	await _d.tap(&"slot_1")
	await _d.seconds(0.6)
	_d.check("the same key puts it away", player.equipment.current == &"", player.equipment.current)
	await _d.tap(&"item_next")
	await _d.seconds(0.9)
	_d.check("the wheel takes the next item", player.equipment.current == &"wrench")
	Inventory.equip(&"")
	await _d.seconds(0.6)


func _consume() -> void:
	var player := _d.player
	player.health = 40.0
	var had := Inventory.count(&"bandage")
	Inventory.quick_item = &"bandage"
	await _d.tap(&"use_quick_item")
	_d.check(
		"using takes a moment",
		is_equal_approx(player.health, 40.0) and player.action_progress > 0.0
	)
	await _d.seconds(1.3)
	_d.near("bandage heals", player.health, 80.0, 1.0)
	_d.check("and is used up", Inventory.count(&"bandage") == had - 1)
	Inventory.add(&"cork_vest")
	Inventory.use(&"cork_vest")
	_d.near("vest adds armour", player.armor, 50.0, 0.1)
	var health := player.health
	player.apply_damage(40.0, {"kind": &"shot", "direction": Vector3.BACK})
	_d.near("armour soaks most of a hit", health - player.health, 14.0, 0.1)
	_d.near("and wears down", player.armor, 24.0, 0.1)
	player.armor = 0.0
	player.vitals.revive()
	_d.check("does not waste food when healthy", not Inventory.use(&"bandage"))
	Inventory.add(&"dive_kit")
	_d.near("the diving kit holds more air", player.vitals.breath_capacity, 260.0, 0.1)
	Inventory.remove(&"dive_kit")
	_d.near("and stops when it is gone", player.vitals.breath_capacity, 40.0, 0.1)
	Inventory.use(&"flashlight")
	_d.check("the lantern lights up", player.equipment.flashlight.is_on())
	Inventory.use(&"flashlight")


func _limits() -> void:
	var player := _d.player
	_d.check("a full stack takes no more", Inventory.add(&"ammo_light", 999) == 180 - 24)
	Inventory.remove(&"ammo_light", 156)
	var fitted := Inventory.add(&"repair_kit", 3) + Inventory.add(&"plate_vest", 1)
	fitted += (
		Inventory.add(&"dive_kit", 1) + Inventory.add(&"parachute", 1) + Inventory.add(&"farol", 1)
	)
	_d.check("weight has a limit", Inventory.weight() <= Inventory.capacity(), Inventory.weight())
	_d.check("something had to stay", fitted < 7, fitted)
	for id: StringName in [&"repair_kit", &"plate_vest", &"dive_kit", &"parachute", &"farol"]:
		Inventory.remove(id, Inventory.count(id))
	var had := Inventory.count(&"water")
	await _d.place(_base + Vector3(6.0, 0.0, 0.0))
	_d.check(
		"drops an item", Inventory.drop(&"water") == 1 and Inventory.count(&"water") == had - 1
	)
	await _d.ticks(12)
	_d.check(
		"which can be taken back", "Água" in player.interaction_prompt, player.interaction_prompt
	)
	await _d.tap(&"interact")
	_d.check("and is", Inventory.count(&"water") == had, Inventory.count(&"water"))


func _containers() -> void:
	var player := _d.player
	var spot := _base + Vector3(12.0, 0.0, 0.0)
	for kind: StringName in LootContainer.KINDS:
		# Apart from each other: what does not fit in the bag spills out.
		spot.x += 6.0
		await _d.place(spot)
		var box := LootContainer.build(kind)
		_course.add_child(box)
		box.global_position = spot + Vector3(0.0, -0.05, -1.2)
		await _d.ticks(12)
		var before := _worth()
		var prompt := player.interaction_prompt
		_d.check("%s has a prompt" % kind, prompt == box.prompt, prompt)
		await _d.tap(&"interact")
		await _d.seconds(LootContainer.KINDS[kind]["seconds"] + 0.4)
		_d.check("%s opens" % kind, box.is_open)
		# A tool the player already owns stays on the ground.
		var spilled := _course.get_children().any(
			func(node: Node) -> bool:
				return (
					node is ItemPickup
					and box.global_position.distance_to(node.global_position) < 2.5
				)
		)
		_d.check("%s holds something" % kind, _worth() > before or spilled, _worth() - before)
		box.queue_free()
		await _d.ticks(2)


## Everything carried, in money.
func _worth() -> int:
	var sum := Economy.cash
	for id: StringName in Inventory.items:
		sum += ItemDb.get_item(id).price * Inventory.count(id)
	return sum
