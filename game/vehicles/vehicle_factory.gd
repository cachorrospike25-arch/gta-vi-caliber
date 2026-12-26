class_name VehicleFactory
extends RefCounted
## Builds drivable vehicles from the catalogue.


## custom: saved customization (see VehicleCustomization) or {}.
static func create(spec_id: StringName, custom: Dictionary = {}) -> Vehicle:
	var spec := VehicleCatalog.get_spec(spec_id)
	if spec == null:
		push_warning("Unknown vehicle '%s'" % spec_id)
		spec = VehicleCatalog.get_spec(&"sedan")
	var vehicle := _blank(spec)
	vehicle.name = String(spec.id).to_pascal_case()
	vehicle.setup(spec, custom)
	return vehicle


static func _blank(spec: VehicleSpec) -> Vehicle:
	if String(spec.category).begins_with("moto"):
		return Bike.new()
	return Boat.new() if spec.category == &"boat" else Vehicle.new()
