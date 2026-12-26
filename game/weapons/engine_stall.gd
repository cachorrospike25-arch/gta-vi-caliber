class_name EngineStall
extends Node
## Keeps a vehicle dead for a while when the Vehicle class has no stall() of
## its own: as a child it runs after the vehicle and overrules its engine.

var left: float = 0.0


func _physics_process(delta: float) -> void:
	var car := get_parent() as VehicleBody3D
	left -= delta
	if car == null or left <= 0.0:
		queue_free()
		return
	car.engine_force = 0.0
	car.brake = maxf(car.brake, 6.0)
