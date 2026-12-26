class_name ItemDb
extends RefCounted
## Every item of the game, built once from ItemTable (general items) and
## EquipmentTable (things that go in the hand to fight or work).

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


## Lets another module add its own item (mission objects). Call it again
## after every start: registered items are not part of the save file.
static func register(item: ItemDef) -> void:
	_ensure()
	_items[item.id] = item


static func _ensure() -> void:
	if not _items.is_empty():
		return
	for category: StringName in ItemTable.ROWS:
		for row: Dictionary in ItemTable.ROWS[category]:
			_items[row["id"]] = ItemDef.from_row(row, category)
	for row in EquipmentTable.ROWS:
		_items[row["id"]] = ItemDef.from_row(row, &"equipment")
