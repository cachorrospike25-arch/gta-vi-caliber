class_name InventoryRules
extends RefCounted
## Pure bag arithmetic: stacks, weight, quick slots, choosing what to eat.
## Covered by tests/unit/test_gameplay_inventory.gd.

const SLOTS: int = 8
const BASE_CAPACITY: float = 32.0


## How many units of an item can still be carried.
static func room_for(
	wanted: int, held: int, max_stack: int, unit_weight: float, free_weight: float
) -> int:
	var room := mini(maxi(wanted, 0), maxi(max_stack - held, 0))
	if unit_weight <= 0.0:
		return room
	return mini(room, maxi(floori((free_weight + 0.0001) / unit_weight), 0))


static func total_weight(items: Dictionary) -> float:
	var sum := 0.0
	for id: StringName in items:
		var item := ItemDb.get_item(id)
		if item != null:
			sum += item.weight * float(items[id])
	return sum


## Can this be carried in the hand?
static func is_hand_item(item: ItemDef) -> bool:
	return item != null and (item.category == &"equipment" or item.data.get("hand", false))


## Order the wheel walks through: empty hands, then quick slots, then the
## rest of the hand items in table order.
static func cycle_order(slots: Array[StringName], items: Dictionary) -> Array[StringName]:
	var order: Array[StringName] = [&""]
	for id in slots:
		if items.has(id) and id not in order and is_hand_item(ItemDb.get_item(id)):
			order.append(id)
	for item in ItemDb.all():
		if items.has(item.id) and item.id not in order and is_hand_item(item):
			order.append(item.id)
	return order


static func step_cycle(order: Array[StringName], current: StringName, step: int) -> StringName:
	if order.is_empty():
		return &""
	var index := order.find(current)
	return order[posmod(maxi(index, 0) + step, order.size())]


## First empty quick slot, or -1.
static func free_slot(slots: Array[StringName]) -> int:
	return slots.find(&"")


## Healing item that wastes the least: the smallest one that covers the
## missing health, else the strongest available.
static func best_heal(items: Dictionary, missing: float) -> StringName:
	var best: StringName = &""
	var best_heal := 0.0
	for id: StringName in items:
		var item := ItemDb.get_item(id)
		if item == null or item.category != &"consumable":
			continue
		var heals: float = item.data.get("heal", 0.0)
		if heals <= 0.0:
			continue
		var covers := heals >= missing
		var best_covers := best_heal >= missing
		var better := heals < best_heal if covers and best_covers else heals > best_heal
		if best == &"" or better:
			best = id
			best_heal = heals
	return best
