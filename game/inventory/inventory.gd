extends Node
## Player's items (autoload `Inventory`): what is carried, what is in hand,
## quick slots and loaded clips. Rules live in InventoryRules, effects of
## using something in ItemUse.

const START_ITEMS: Dictionary = {&"flashlight": 1, &"water": 2, &"bandage": 1}
## Chance that a lock pick bends when it opens a door.
const LOCKPICK_BREAK: float = 0.35

## Item id -> quantity.
var items: Dictionary = {}
var equipped: StringName = &""
## Eight item ids; &"" means empty.
var quick_slots: Array[StringName] = []
## Equipment id -> charges left in the clip.
var clips: Dictionary = {}
## Consumable on the quick key; &"" picks the most sensible one.
var quick_item: StringName = &""
## Collectible id -> how many were ever found (selling does not undo it).
var discovered: Dictionary = {}


func _init() -> void:
	quick_slots.resize(InventoryRules.SLOTS)
	quick_slots.fill(&"")


func _ready() -> void:
	SaveSystem.register("inventory", self)


# --- contents ----------------------------------------------------------------


## Returns how many fitted.
func add(id: StringName, quantity: int = 1) -> int:
	var item := ItemDb.get_item(id)
	if item == null:
		push_warning("unknown item: %s" % id)
		return 0
	var fitted := room_for(id, quantity)
	if fitted <= 0:
		return 0
	var is_new := not items.has(id)
	items[id] = count(id) + fitted
	if is_new:
		_welcome(item)
	Events.inventory_changed.emit()
	_announce_ammo(id)
	return fitted


## A piece of a collection was found at its own place in the world; bought,
## given or dropped ones do not count. The last piece pays the reward.
func discover(id: StringName) -> void:
	var item := ItemDb.get_item(id)
	if item == null or not item.data.has("set"):
		return
	var found := int(discovered.get(id, 0)) + 1
	if found > int(item.data["set"]):
		return
	discovered[id] = found
	if found == int(item.data["set"]):
		Economy.earn(item.data["reward"], "Coleção completa")
		Game.add_stat(&"collections_completed")
		var text := "Coleção completa: %s. Um colecionador pagou R$ %d."
		Events.notify.emit(text % [item.name, item.data["reward"]], &"success")


## First copy of something: a loaded clip and a quick slot, if one is free.
func _welcome(item: ItemDef) -> void:
	if item.data.has("clip") and not clips.has(item.id):
		clips[item.id] = item.data["clip"]
	if item.category not in [&"equipment", &"consumable", &"tool"]:
		return
	if (
		item.category == &"tool"
		and item.data.get("tool") in [&"parachute", &"dive_kit", &"backpack"]
	):
		return
	var slot := InventoryRules.free_slot(quick_slots)
	if slot >= 0 and item.id not in quick_slots:
		quick_slots[slot] = item.id


func remove(id: StringName, quantity: int = 1) -> bool:
	if quantity <= 0 or count(id) < quantity:
		return false
	items[id] = count(id) - quantity
	if items[id] <= 0:
		items.erase(id)
		if equipped == id:
			equip(&"")
		var slot := quick_slots.find(id)
		if slot >= 0 and ItemDb.get_item(id).max_stack == 1:
			quick_slots[slot] = &""
	Events.inventory_changed.emit()
	_announce_ammo(id)
	return true


func count(id: StringName) -> int:
	return items.get(id, 0)


func has(id: StringName) -> bool:
	return count(id) > 0


func room_for(id: StringName, quantity: int = 1) -> int:
	var item := ItemDb.get_item(id)
	if item == null:
		return 0
	return InventoryRules.room_for(
		quantity, count(id), item.max_stack, item.weight, capacity() - weight()
	)


## Items of one category the player owns.
func of_category(category: StringName) -> Array[ItemDef]:
	return ItemDb.of_category(category).filter(func(item: ItemDef) -> bool: return has(item.id))


func weight() -> float:
	return InventoryRules.total_weight(items)


func capacity() -> float:
	var extra := 0.0
	if has(&"dry_bag"):
		extra = ItemDb.get_item(&"dry_bag").data["capacity"]
	return InventoryRules.BASE_CAPACITY + extra


## Drops units in front of the player. Returns how many were dropped.
func drop(id: StringName, quantity: int = 1) -> int:
	var item := ItemDb.get_item(id)
	if item == null or not item.is_droppable() or Game.player == null:
		return 0
	var amount := mini(quantity, count(id))
	if amount <= 0 or not remove(id, amount):
		return 0
	PickupManager.drop(id, amount, Game.player)
	return amount


# --- hands -------------------------------------------------------------------


## Takes an owned hand item, or empties the hands with &"".
func equip(id: StringName) -> void:
	if id != &"" and not (has(id) and InventoryRules.is_hand_item(ItemDb.get_item(id))):
		return
	equipped = id
	Events.equipped_changed.emit(id)
	_announce_clip()


## Uses a consumable or tool. Returns true when something happened.
func use(id: StringName) -> bool:
	var item := ItemDb.get_item(id)
	if item == null or not has(id):
		return false
	if InventoryRules.is_hand_item(item):
		equip(&"" if equipped == id else id)
		return true
	return ItemUse.apply(item, Game.player)


func assign_slot(index: int, id: StringName) -> void:
	if index < 0 or index >= quick_slots.size():
		return
	var old := quick_slots.find(id)
	if old >= 0 and id != &"":
		quick_slots[old] = quick_slots[index]
	quick_slots[index] = id
	Events.inventory_changed.emit()


## What the quick key would use now.
func current_quick_item() -> StringName:
	if quick_item != &"" and has(quick_item):
		return quick_item
	var missing := 100.0
	if Game.player != null:
		missing = Game.player.max_health - Game.player.health
	return InventoryRules.best_heal(items, missing)


## Every use may bend the lock pick.
func wear_lockpick() -> void:
	if randf() < LOCKPICK_BREAK and remove(&"lockpick"):
		Events.notify.emit("A gazua entortou.", &"warning")


# --- clips -------------------------------------------------------------------


func clip_of(id: StringName) -> int:
	return clips.get(id, 0)


func set_clip(id: StringName, charges: int) -> void:
	clips[id] = maxi(charges, 0)
	if id == equipped:
		_announce_clip()


## Loose ammunition for a piece of equipment.
func reserve_of(id: StringName) -> int:
	var item := ItemDb.get_item(id)
	if item == null:
		return 0
	if item.data.get("class") == &"throw":
		return count(id)
	return count(item.data["ammo"]) if item.data.has("ammo") else 0


func _announce_clip() -> void:
	Events.ammo_changed.emit(clip_of(equipped), reserve_of(equipped))


func _announce_ammo(id: StringName) -> void:
	var item := ItemDb.get_item(equipped)
	if item != null and (item.id == id or item.data.get("ammo") == id):
		_announce_clip()


# --- persistence -------------------------------------------------------------


func reset_state() -> void:
	items.clear()
	clips.clear()
	discovered.clear()
	quick_slots.fill(&"")
	quick_item = &""
	equip(&"")
	for id: StringName in START_ITEMS:
		add(id, START_ITEMS[id])
	Events.inventory_changed.emit()


func save_data() -> Dictionary:
	return {
		"items": items.duplicate(),
		"equipped": equipped,
		"slots": quick_slots.duplicate(),
		"clips": clips.duplicate(),
		"quick_item": quick_item,
		"discovered": discovered.duplicate(),
	}


## Items this version no longer knows are left behind.
func load_data(data: Dictionary) -> void:
	items.clear()
	var held: Dictionary = data.get("items", {})
	for id: StringName in held:
		if ItemDb.get_item(id) != null and int(held[id]) > 0:
			items[id] = int(held[id])
	clips = data.get("clips", {}).duplicate()
	discovered = data.get("discovered", {}).duplicate()
	quick_item = data.get("quick_item", &"")
	quick_slots.fill(&"")
	var saved: Array = data.get("slots", [])
	for index in mini(saved.size(), quick_slots.size()):
		quick_slots[index] = saved[index] if ItemDb.get_item(saved[index]) != null else &""
	equipped = &""
	equip(data.get("equipped", &""))
	Events.inventory_changed.emit()
