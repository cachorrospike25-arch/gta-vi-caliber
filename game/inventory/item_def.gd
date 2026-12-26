class_name ItemDef
extends RefCounted
## Data for one item. Categories: &"equipment" (goes in hand), &"ammo",
## &"consumable", &"tool", &"clothing", &"collectible", &"mission".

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
