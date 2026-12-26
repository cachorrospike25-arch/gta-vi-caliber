class_name HandBehaviour
extends RefCounted
## What the hands do with the current item. One instance per kind (melee,
## launcher, throwable, lens); EquipmentController ticks the active one.

var hands: EquipmentController
var player: Player
var item: ItemDef = null
var data: Dictionary = {}


func _init(controller: EquipmentController) -> void:
	hands = controller
	player = controller.player


func take(new_item: ItemDef) -> void:
	item = new_item
	data = new_item.data if new_item != null else {}


func put_away() -> void:
	interrupt()


## Runs every physics tick while the player may use equipment.
func tick(_delta: float) -> void:
	pass


## A hit, a fall or a swap cancels whatever was going on.
func interrupt() -> void:
	pass


func grip() -> StringName:
	return data.get("grip", &"none")


func crosshair() -> StringName:
	return &"none"


## Cone half-angle in degrees.
func spread() -> float:
	return 0.0


func zoom() -> float:
	return 1.0


func uses_lens() -> bool:
	return false


## Keep the body square to the camera?
func wants_strafe() -> bool:
	return player.input.aim


## 0..1 how far the item is raised to the aiming pose.
func aim_weight() -> float:
	return 0.0


## True while an action must not be cut by a flinch or a reload.
func is_busy() -> bool:
	return false
