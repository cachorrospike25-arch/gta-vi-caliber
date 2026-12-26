class_name VehicleFactory
extends RefCounted
## STUB (owner: Vehicles). Builds drivable vehicles from the catalog.


## custom: saved customization (see Vehicle.customization) or {}.
static func create(spec_id: StringName, custom: Dictionary = {}) -> Vehicle:
	var scene: PackedScene = load("res://vehicles/greybox/car.tscn")
	var vehicle: Vehicle = scene.instantiate()
	vehicle.spec = VehicleCatalog.get_spec(spec_id)
	vehicle.customization = custom
	vehicle.collision_layer = Layers.VEHICLE
	vehicle.collision_mask = Layers.HITTABLE
	return vehicle
