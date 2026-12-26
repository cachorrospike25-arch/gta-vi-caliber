extends Node
## STUB (owner: Gameplay). Player's items (autoload `Inventory`).

## Item id -> quantity.
var items: Dictionary = {}
var equipped: StringName = &""


func _ready() -> void:
	SaveSystem.register("inventory", self)


## Returns how many fitted.
func add(id: StringName, quantity: int = 1) -> int:
	var item := ItemDb.get_item(id)
	if item == null:
		push_warning("unknown item: %s" % id)
		return 0
	var before: int = items.get(id, 0)
	var after := mini(before + quantity, item.max_stack)
	items[id] = after
	Events.inventory_changed.emit()
	return after - before


func remove(id: StringName, quantity: int = 1) -> bool:
	if count(id) < quantity:
		return false
	items[id] -= quantity
	if items[id] <= 0:
		items.erase(id)
		if equipped == id:
			equip(&"")
	Events.inventory_changed.emit()
	return true


func count(id: StringName) -> int:
	return items.get(id, 0)


func has(id: StringName) -> bool:
	return count(id) > 0


func equip(id: StringName) -> void:
	equipped = id
	Events.equipped_changed.emit(id)


## Uses a consumable or tool. Returns true when something happened.
func use(_id: StringName) -> bool:
	return false


func reset_state() -> void:
	items.clear()
	equipped = &""


func save_data() -> Dictionary:
	return {"items": items, "equipped": equipped}


func load_data(data: Dictionary) -> void:
	items = data.get("items", {})
	equip(data.get("equipped", &""))
	Events.inventory_changed.emit()
