class_name Interactable
extends Area3D
## Anything the player can use with the interact key. Add one as a child,
## set prompt, connect `interacted`. The player shows the prompt of the best
## candidate in range and calls interact().

signal interacted(by: Node3D)

@export var prompt: String = "Usar"
@export var enabled: bool = true
## Higher wins when several are in range (vehicles use 0).
@export var priority: int = 1


static func create(prompt_text: String, radius: float = 1.6) -> Interactable:
	var area := Interactable.new()
	area.prompt = prompt_text
	var shape := CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = radius
	shape.shape = sphere
	area.add_child(shape)
	return area


func _init() -> void:
	collision_layer = Layers.INTERACTABLE
	collision_mask = 0
	monitoring = false


func interact(by: Node3D) -> void:
	if enabled:
		interacted.emit(by)
