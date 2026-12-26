class_name UsableArea
extends Area3D
## Base of this module's pickups and containers. Same shape as the project's
## Interactable (prompt, enabled, priority, interacted, interact()), so the
## player treats both alike. `priority` is the native Area3D property.

signal interacted(by: Node3D)

@export var prompt: String = "Usar"
@export var enabled: bool = true


func _init() -> void:
	collision_layer = Layers.INTERACTABLE
	collision_mask = 0
	monitoring = false
	priority = 1


func interact(by: Node3D) -> void:
	if enabled:
		interacted.emit(by)


## Is this area something the interact key works on? True for UsableArea and
## for every Interactable of the other modules.
static func is_usable(area: Object) -> bool:
	return area is Area3D and area.has_method(&"interact") and bool(area.get(&"enabled"))
