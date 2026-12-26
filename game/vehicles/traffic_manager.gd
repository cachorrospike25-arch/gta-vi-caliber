class_name TrafficManager
extends Node3D
## STUB (owner: Vehicles). Ambient and parked vehicles around Game.player.


func _ready() -> void:
	Game.traffic = self


## Spawns a vehicle the pool will not recycle (missions, garage, police).
func spawn_persistent(
	spec_id: StringName, position: Vector3, yaw: float = 0.0, custom: Dictionary = {}
) -> Vehicle:
	var vehicle := VehicleFactory.create(spec_id, custom)
	add_child(vehicle)
	vehicle.global_position = position + Vector3.UP * 0.6
	vehicle.rotation.y = yaw
	return vehicle


## Puts an AI at the wheel following roads to `target` (police, missions).
## style: &"calm", &"fast", &"chase". Returns the driver controller.
func drive_to(_vehicle: Vehicle, _target: Vector3, _style: StringName = &"calm") -> Node:
	return null


func clear_area(_center: Vector3, _radius: float) -> void:
	pass
