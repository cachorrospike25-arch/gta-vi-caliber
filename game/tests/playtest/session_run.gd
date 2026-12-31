extends RefCounted
## The same player inside the real game: a new session, an item lying in the
## city, going down and waking up at the hospital, saving and continuing.
## Uses the autosave slot, so run it with a scratch XDG_DATA_HOME.

const Driver := preload("res://tests/playtest/driver.gd")
const Course := preload("res://tests/playtest/course.gd")

var _d: Driver
var _main: Node


func run(driver: Driver, course: Course) -> void:
	_d = driver
	_d.release_all()
	_d.player = null
	course.queue_free()
	await _d.ticks(2)
	_main = load("res://systems/main.tscn").instantiate()
	_d.tree.root.add_child(_main)
	await _d.tree.process_frame
	Missions.auto_start = false
	if not await _start(true):
		return
	await _new_game()
	await _city_pickup()
	await _hospital()
	await _save_and_continue()
	_main.call("end_session")
	await _d.ticks(2)
	_main.queue_free()
	await _d.ticks(2)


func _start(is_new: bool) -> bool:
	_main.call("start_session", is_new)
	for _i in 7200:
		if Game.is_playing():
			break
		await _d.tree.process_frame
	_d.player = Game.player
	await _d.seconds(0.5)
	return _d.check("a session starts", Game.is_playing() and _d.player != null)


func _new_game() -> void:
	var player := _d.player
	_d.check("stands in the city", player.is_on_floor(), player.global_position)
	_d.check("starts with a few things", Inventory.count(&"flashlight") == 1, Inventory.items)
	var from := player.global_position
	_d.hold(&"move_forward")
	await _d.seconds(1.0)
	_d.release_all()
	_d.check("can walk there", player.global_position.distance_to(from) > 2.0)


## The nearest item of the static catalogue, taken from the ground.
func _city_pickup() -> void:
	var player := _d.player
	var spot: Dictionary = {}
	for row: Dictionary in PickupCatalog.spots():
		var gap: float = row["position"].distance_to(player.global_position)
		var item := ItemDb.get_item(row["what"])
		if item == null or item.category == &"ammo":
			continue
		if spot.is_empty() or gap < spot["position"].distance_to(player.global_position):
			spot = row
	player.teleport(spot["position"] + Vector3(0.0, 0.3, 0.9))
	await Game.world.prepare_area(player.global_position)
	player.snap_to_ground()
	var before := Inventory.count(spot["what"])
	var laid := func() -> bool: return PickupManager.find(spot["uid"]) != null
	_d.check("an item lies in the city", await _d.until(laid, 3.0), spot)
	var pickup := PickupManager.find(spot["uid"])
	if pickup == null:
		return
	var to := pickup.global_position - player.global_position
	player.camera.look(PlayerMotion.yaw_of(to), -0.4)
	await _d.ticks(12)
	await _d.tap(&"interact")
	await _d.seconds(0.3)
	_d.check("and can be taken", Inventory.count(spot["what"]) > before, player.interaction_prompt)
	await _d.seconds(1.0)
	_d.check("and stays gone", PickupManager.find(spot["uid"]) == null)


func _hospital() -> void:
	var player := _d.player
	var money := Economy.cash + Economy.bank
	var fell_at := player.global_position
	player.apply_damage(500.0, {"kind": &"shot", "direction": Vector3.BACK})
	await _d.ticks(2)
	_d.check("goes down", player.is_down() and player.state_id() == &"downed", player.state_id())
	var back := func() -> bool: return player.state_id() == &"ground"
	_d.check("wakes up", await _d.until(back, 30.0), player.state_id())
	var ward := PoiCatalog.nearest(&"hospital", fell_at)
	var gap := player.global_position.distance_to(ward["pos"])
	_d.check("outside the nearest hospital", gap < 6.0, gap)
	_d.near("healthy", player.health, player.max_health, 0.01)
	var paid := money - Economy.cash - Economy.bank
	_d.check("and a bill was paid", paid == mini(PlayerTuning.HOSPITAL_FEE, money), paid)
	await _d.seconds(0.5)
	_d.check("on solid ground", player.is_on_floor(), player.global_position)


func _save_and_continue() -> void:
	var player := _d.player
	Inventory.add(&"maresia")
	Inventory.add(&"ammo_light", 30)
	Inventory.add(&"wrench")
	Inventory.assign_slot(0, &"wrench")
	Inventory.assign_slot(4, &"maresia")
	Inventory.quick_item = &"bandage"
	Inventory.equip(&"maresia")
	await _d.seconds(0.7)
	_d.hold(&"aim")
	await _d.seconds(0.4)
	await _d.tap(&"fire")
	_d.release_all()
	await _d.seconds(0.5)
	player.health = 64.0
	player.armor = 25.0
	var was := {
		"items": Inventory.items.duplicate(),
		"slots": Inventory.quick_slots.duplicate(),
		"clip": Inventory.clip_of(&"maresia"),
		"cash": Economy.cash,
		"at": player.global_position,
	}
	_d.check("something was fired", was["clip"] == 11, was["clip"])
	_main.call("end_session")
	await _d.ticks(3)
	_d.check("the session is over", Game.player == null and not Game.is_playing())
	if not await _start(false):
		return
	player = _d.player
	_d.check("items came back", Inventory.items == was["items"], Inventory.items)
	_d.check("quick slots came back", Inventory.quick_slots == was["slots"], Inventory.quick_slots)
	_d.check("the quick item too", Inventory.quick_item == &"bandage", Inventory.quick_item)
	_d.check("the clip is as it was", Inventory.clip_of(&"maresia") == was["clip"])
	_d.check("still in the hand", player.equipment.current == &"maresia", player.equipment.current)
	_d.check("money came back", Economy.cash == was["cash"], Economy.cash)
	_d.near("health came back", player.health, 64.0, 1.0)
	_d.near("armour came back", player.armor, 25.0, 0.1)
	_d.near("at the same place", player.global_position.distance_to(was["at"]), 0.0, 1.0)
