class_name PlayerState
extends RefCounted
## One way of moving (ground, air, swim...). The active state owns velocity
## and position for the tick; Player keeps everything else running.

var player: Player
var id: StringName = &""


func _init(owner: Player, state_id: StringName) -> void:
	player = owner
	id = state_id


## args: whatever the caller of Player.change_state passed along.
func enter(_previous: StringName, _args: Dictionary) -> void:
	pass


func exit(_next: StringName) -> void:
	pass


## Advances one physics tick. May call player.change_state() and return.
func tick(_delta: float) -> void:
	pass


## Pose family for CharacterRig.set_locomotion.
func stance() -> StringName:
	return &"stand"


## Speed the rig should animate at, along the facing.
func rig_speed() -> float:
	return player.velocity.dot(PlayerMotion.forward_of(player.facing))


## Can equipment be raised, fired and swapped in this state?
func allows_equipment() -> bool:
	return false


func allows_interaction() -> bool:
	return false


## Key into OrbitCamera.MODES.
func camera_mode() -> StringName:
	return &"normal"
