extends Node
## STUB (owner: Audio). Every sound in the game (autoload `Sound`).
## Unknown ids are ignored with a debug warning, so callers never break.


## Non-positional effect (interface, notifications).
func play(_id: StringName, _volume_db: float = 0.0) -> void:
	pass


## One-shot at a world position.
func play_at(_id: StringName, _position: Vector3, _volume_db: float = 0.0) -> void:
	pass


## Looping emitter attached to a node; returns the player so the caller can
## change pitch_scale/volume_db. Null when the id is unknown.
func attach_loop(_id: StringName, _parent: Node3D, _volume_db: float = 0.0) -> AudioStreamPlayer3D:
	return null


## Music state: &"menu", &"explore", &"mission", &"chase", &"none"
func set_music(_state: StringName) -> void:
	pass
