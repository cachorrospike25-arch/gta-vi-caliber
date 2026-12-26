class_name CharacterRig
extends Node3D
## STUB (owner: Characters). Visual body plus animation. Origin at the feet,
## faces -Z. Bodies (Player, Npc) own physics; the rig only shows it.

signal action_finished(action: StringName)

var profile: CharacterProfile


## Continuous state, call every frame. speed in m/s along the facing.
## stance: &"stand", &"crouch", &"air", &"swim", &"sit", &"drive", &"ride",
## &"climb"
func set_locomotion(_speed: float, _stance: StringName = &"stand", _turn: float = 0.0) -> void:
	pass


## Aiming pose blends the torso toward pitch (radians); weight 0..1.
## grip: &"none", &"one_hand", &"two_hand", &"melee"
func set_aim(_weight: float, _pitch: float, _grip: StringName = &"one_hand") -> void:
	pass


## One-shot: &"jump", &"land", &"punch", &"kick", &"swing", &"throw", &"fire",
## &"reload", &"interact", &"pickup", &"enter_vehicle", &"exit_vehicle",
## &"hit", &"stumble", &"fall", &"get_up", &"wave", &"talk", &"phone",
## &"cower", &"hands_up", &"drink", &"equip"
func play_action(action: StringName) -> void:
	action_finished.emit.call_deferred(action)


func stop_action() -> void:
	pass


## &"neutral", &"happy", &"angry", &"scared", &"sad", &"surprised", &"pain"
func set_expression(_expression: StringName, _weight: float = 1.0) -> void:
	pass


func set_talking(_talking: bool) -> void:
	pass


## Puts a model in a hand (&"right"/&"left"); null clears it.
func hold(_item: Node3D, _hand: StringName = &"right") -> void:
	pass


## Rebuilds the look from a changed profile (wardrobe, barber).
func apply_profile(new_profile: CharacterProfile) -> void:
	profile = new_profile


## 0 full, 1 reduced, 2 far (cheap pose updates), 3 frozen.
func set_detail(_level: int) -> void:
	pass
