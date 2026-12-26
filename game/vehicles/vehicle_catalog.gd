class_name VehicleCatalog
extends RefCounted
## STUB (owner: Vehicles). All vehicle models.

static var _specs: Dictionary = {}


static func all() -> Array[VehicleSpec]:
	_ensure()
	var result: Array[VehicleSpec] = []
	result.assign(_specs.values())
	return result


static func get_spec(id: StringName) -> VehicleSpec:
	_ensure()
	return _specs.get(id)


static func of_category(category: StringName) -> Array[VehicleSpec]:
	return all().filter(func(spec: VehicleSpec) -> bool: return spec.category == category)


static func _ensure() -> void:
	if not _specs.is_empty():
		return
	for category: StringName in [&"compact", &"sedan", &"police", &"taxi", &"ambulance"]:
		var spec := VehicleSpec.new()
		spec.id = category
		spec.brand = "Greybox"
		spec.model_name = String(category)
		spec.category = category
		_specs[spec.id] = spec
