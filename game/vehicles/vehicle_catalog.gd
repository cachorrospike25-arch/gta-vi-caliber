class_name VehicleCatalog
extends RefCounted
## All vehicle models of Ilhavera. Data lives in vehicles/catalog/.
## get_spec() also accepts a category id and answers with its first model.

## Categories asked for by other modules, in case a model is missing.
const STAND_INS: Dictionary = {
	&"police": &"sedan",
	&"taxi": &"sedan",
	&"ambulance": &"suv",
	&"service": &"pickup",
	&"van": &"suv",
	&"truck": &"pickup",
	&"bus": &"pickup",
	&"super": &"sport",
	&"luxury": &"sedan",
	&"classic": &"compact",
}

static var _specs: Dictionary = {}


static func all() -> Array[VehicleSpec]:
	_ensure()
	var result: Array[VehicleSpec] = []
	result.assign(_specs.values())
	return result


static func get_spec(id: StringName) -> VehicleSpec:
	_ensure()
	if _specs.has(id):
		return _specs[id]
	for spec: VehicleSpec in _specs.values():
		if spec.category == id:
			return spec
	return get_spec(STAND_INS[id]) if STAND_INS.has(id) else null


static func of_category(category: StringName) -> Array[VehicleSpec]:
	return all().filter(func(spec: VehicleSpec) -> bool: return spec.category == category)


static func _ensure() -> void:
	if not _specs.is_empty():
		return
	for entry: Dictionary in StreetFleet.DATA:
		var spec := read(entry)
		_specs[spec.id] = spec


## One catalogue entry as a VehicleSpec.
static func read(entry: Dictionary) -> VehicleSpec:
	var spec := VehicleSpec.new()
	spec.id = entry["id"]
	spec.brand = entry["brand"]
	spec.model_name = entry["name"]
	spec.category = entry["category"]
	spec.price = entry["price"]
	spec.top_speed = float(entry["top"]) / 3.6
	spec.braking = entry["braking"]
	spec.grip = entry["grip"]
	spec.mass = entry["mass"]
	spec.max_steer = entry["steer"]
	spec.drive = entry["drive"]
	spec.seats = entry["seats"]
	spec.size = entry["size"]
	spec.traffic_weight = entry["weight"]
	spec.wealth_range = entry["wealth"]
	spec.colors = FleetColors.of(entry["colors"])
	spec.build = (entry["build"] as Dictionary).duplicate(true)
	spec.build.get_or_add("model", String(spec.id))
	spec.acceleration = Drivetrain.reference_speed(spec) / float(entry["sprint"])
	return spec
