class_name PopulationManager
extends Node3D
## STUB (owner: Characters). Spawns, recycles and schedules pedestrians
## around Game.player.


func _ready() -> void:
	Game.population = self


## Spawns a person that the pool will not recycle (missions, shops, police).
func spawn_persistent(profile: CharacterProfile, position: Vector3, yaw: float = 0.0) -> Npc:
	var npc := Npc.create(profile)
	add_child(npc)
	npc.global_position = position
	npc.rotation.y = yaw
	return npc


## Removes ambient people near a point (mission staging).
func clear_area(_center: Vector3, _radius: float) -> void:
	pass
