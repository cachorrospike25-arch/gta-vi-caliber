class_name ItemDef
extends RefCounted
## Data for one item. Categories: &"equipment" (goes in hand), &"ammo",
## &"consumable", &"tool", &"clothing", &"collectible", &"mission".

const ICON_PATH: String = "res://inventory/icons/%s.png"
const MODEL_PATH: String = "res://inventory/models/%s.glb"

var id: StringName
var name: String
var description: String
var category: StringName
var price: int = 0
var max_stack: int = 1
## Path to the icon texture.
var icon: String = ""
## Category-specific numbers (damage, rate, clip, ammo id, heal...).
var data: Dictionary = {}
## Kilograms per unit; mission items and ammo in hand weigh nothing extra.
var weight: float = 0.0
## Path to the 3D model used in hand, on the ground and in shops.
var model: String = ""


## Builds an item from a table row: id, name, text, price, stack, weight, data.
static func from_row(row: Dictionary, item_category: StringName) -> ItemDef:
	var item := ItemDef.new()
	item.id = row["id"]
	item.name = row["name"]
	item.description = row.get("text", "")
	item.category = item_category
	item.price = row.get("price", 0)
	item.max_stack = row.get("stack", 1)
	item.weight = row.get("weight", 0.0)
	item.data = row.get("data", {})
	item.icon = ICON_PATH % row.get("icon", item.id)
	item.model = MODEL_PATH % row.get("model", item.id)
	return item


## Can the player throw it away or sell it?
func is_droppable() -> bool:
	return category != &"mission" and not data.get("bound", false)
