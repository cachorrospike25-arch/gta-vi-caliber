extends RefCounted
## Item tables, carrying rules, loot and the world catalogue.

const CATEGORIES: Array[StringName] = [
	&"equipment", &"ammo", &"consumable", &"tool", &"clothing", &"collectible", &"mission"
]


func _inventory() -> Node:
	return (Engine.get_main_loop() as SceneTree).root.get_node("Inventory")


func _fail(message: String) -> bool:
	print("    ", message)
	return false


func test_every_item_is_complete() -> bool:
	var seen: Dictionary = {}
	for item in ItemDb.all():
		if seen.has(item.id):
			return _fail("%s twice" % item.id)
		seen[item.id] = true
		if item.name.length() < 3 or item.description.length() < 10:
			return _fail("%s has no text" % item.id)
		if item.category not in CATEGORIES or item.max_stack < 1 or item.weight < 0.0:
			return _fail("%s has odd numbers" % item.id)
		if item.category in [&"equipment", &"consumable", &"ammo"] and item.price <= 0:
			return _fail("%s has no price" % item.id)
	return seen.size() >= 50


func test_equipment_points_at_real_ammunition() -> bool:
	for item in ItemDb.of_category(&"equipment"):
		var ammo: StringName = item.data.get("ammo", &"")
		if ammo == &"":
			continue
		var load := ItemDb.get_item(ammo)
		if load == null or load.category != &"ammo" or load.max_stack < int(item.data["clip"]):
			return _fail("%s uses %s" % [item.id, ammo])
	return true


func test_room_is_limited_by_stack_and_weight() -> bool:
	return (
		InventoryRules.room_for(10, 3, 5, 0.1, 30.0) == 2
		and InventoryRules.room_for(10, 0, 99, 2.0, 5.0) == 2
		and InventoryRules.room_for(10, 0, 99, 0.0, 0.0) == 10
		and InventoryRules.room_for(1, 0, 1, 2.0, 1.9) == 0
		and InventoryRules.room_for(-4, 0, 9, 0.0, 1.0) == 0
	)


func test_the_wheel_starts_with_empty_hands_and_wraps() -> bool:
	var slots: Array[StringName] = [&"", &"maresia"]
	var order := InventoryRules.cycle_order(slots, {&"wrench": 1, &"maresia": 1, &"water": 2})
	return (
		order == ([&"", &"maresia", &"wrench"] as Array[StringName])
		and InventoryRules.step_cycle(order, &"wrench", 1) == &""
		and InventoryRules.step_cycle(order, &"", -1) == &"wrench"
	)


func test_heals_with_the_smallest_thing_that_is_enough() -> bool:
	var bag := {&"bandage": 1, &"first_aid": 1, &"water": 3}
	var small := InventoryRules.best_heal(bag, 5.0)
	var large := InventoryRules.best_heal(bag, 95.0)
	return (
		small != &"first_aid"
		and large == &"first_aid"
		and InventoryRules.best_heal({&"wrench": 1}, 50.0) == &""
	)


func test_inventory_round_trip_through_json() -> bool:
	var inventory := _inventory()
	var before: Dictionary = inventory.call("save_data")
	inventory.call("reset_state")
	inventory.call("add", &"maresia")
	inventory.call("add", &"ammo_light", 17)
	inventory.call("assign_slot", 3, &"maresia")
	inventory.call("set_clip", &"maresia", 5)
	var saved: Dictionary = bytes_to_var(var_to_bytes(inventory.call("save_data")))
	inventory.call("reset_state")
	inventory.call("load_data", saved)
	var slots: Array = inventory.get("quick_slots")
	var same: bool = (
		inventory.call("count", &"ammo_light") == 17
		and inventory.call("clip_of", &"maresia") == 5
		and slots[3] == &"maresia"
	)
	inventory.call("load_data", before)
	return same


func test_loading_forgets_items_that_no_longer_exist() -> bool:
	var inventory := _inventory()
	var before: Dictionary = inventory.call("save_data")
	inventory.call("load_data", {"items": {&"old_thing": 3, &"water": 1}, "equipped": &"old_thing"})
	var items: Dictionary = inventory.get("items")
	var clean: bool = not items.has(&"old_thing") and items.get(&"water") == 1
	clean = clean and inventory.get("equipped") == &""
	inventory.call("load_data", before)
	return clean


func test_loot_follows_the_weights() -> bool:
	var rows := [[3.0, &"a", 1, 1], [1.0, &"b", 1, 1]]
	return (
		LootTable.pick(rows, 0.0) == 0
		and LootTable.pick(rows, 0.74) == 0
		and LootTable.pick(rows, 0.76) == 1
		and LootTable.pick(rows, 1.0) == 1
		and LootTable.pick([], 0.5) == -1
	)


func test_loot_tables_hold_real_things_without_repeats() -> bool:
	var random := RandomNumberGenerator.new()
	random.seed = 4
	for table: StringName in LootTable.TABLES:
		for _i in 60:
			var seen: Array[StringName] = []
			for row in LootTable.roll(table, random):
				var id: StringName = row["id"]
				if id in seen or (id != &"cash" and ItemDb.get_item(id) == null):
					return _fail("%s in %s" % [id, table])
				seen.append(id)
	return true


func test_the_catalogue_is_sound() -> bool:
	var seen: Dictionary = {}
	var kinds: Dictionary = {}
	for spot in PickupCatalog.spots():
		var what: StringName = spot["what"]
		if seen.has(spot["uid"]):
			return _fail("%s twice" % spot["uid"])
		seen[spot["uid"]] = true
		kinds[what] = true
		var known := what == &"cash" or LootContainer.KINDS.has(what)
		if not known and ItemDb.get_item(what) == null:
			return _fail("unknown %s" % what)
	return seen.size() >= 60 and kinds.size() >= 15


func test_random_finds_repeat_for_the_same_day() -> bool:
	var tile := MapLayout.tile_of(0.0, 0.0)
	var first := PickupManager.random_spots(tile, 3)
	var second := PickupManager.random_spots(tile, 3)
	return str(first) == str(second)


func test_every_item_has_an_icon_and_a_model() -> bool:
	for item in ItemDb.all():
		if not ResourceLoader.exists(item.icon):
			return _fail("no icon: %s" % item.icon)
		if not ResourceLoader.exists(item.model):
			return _fail("no model: %s" % item.model)
	return true
