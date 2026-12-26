class_name ItemDb
extends RefCounted
## STUB (owner: Gameplay). All items.

static var _items: Dictionary = {}


static func get_item(id: StringName) -> ItemDef:
	_ensure()
	return _items.get(id)


static func all() -> Array[ItemDef]:
	_ensure()
	var result: Array[ItemDef] = []
	result.assign(_items.values())
	return result


static func of_category(category: StringName) -> Array[ItemDef]:
	return all().filter(func(item: ItemDef) -> bool: return item.category == category)


static func _ensure() -> void:
	if not _items.is_empty():
		return
	var water := ItemDef.new()
	water.id = &"water"
	water.name = "Água de coco"
	water.category = &"consumable"
	water.price = 6
	water.max_stack = 10
	water.data = {"heal": 15.0}
	_items[water.id] = water
