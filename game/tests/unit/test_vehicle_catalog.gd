extends RefCounted
## The fleet is complete, consistent with its models, and can be customised.

const WHEELS: String = "res://vehicles/models/wheels.glb"


func test_every_entry_has_a_model_with_the_marks_the_code_needs() -> bool:
	for spec in VehicleCatalog.all():
		var model := VehicleModel.fetch(spec.build["model"])
		if model == null or model.far.size() != 2 or model.parts.is_empty():
			return false
		if spec.category != &"boat" and model.spots("wheels").size() < 2:
			return false
		if model.spots("seat").size() < 1 or model.hull_low.size() < 8:
			return false
	return true


func test_sizes_match_the_models() -> bool:
	for spec in VehicleCatalog.all():
		var box := VehicleModel.fetch(spec.build["model"]).far[0].get_aabb()
		if absf(box.size.z - spec.size.z) > 0.12:
			push_warning("%s length %.2f, model %.2f" % [spec.id, spec.size.z, box.size.z])
			return false
		if box.size.x < spec.size.x - 0.05 or box.size.x > spec.size.x + 0.62:
			push_warning("%s width %.2f, model %.2f" % [spec.id, spec.size.x, box.size.x])
			return false
	return true


func test_far_models_are_cheap() -> bool:
	for spec in VehicleCatalog.all():
		var model := VehicleModel.fetch(spec.build["model"])
		if _triangles(model.far[1]) > 1500 or _triangles(model.far[0]) > 6000:
			return false
	return true


func _triangles(mesh: Mesh) -> int:
	var count := 0
	for i in mesh.get_surface_count():
		count += (mesh.surface_get_arrays(i)[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
	return count


func test_rims_and_tyres_exist() -> bool:
	for spec in VehicleCatalog.all():
		if spec.category == &"boat":
			continue
		if WheelLibrary.mesh(spec.build.get("rim", &"rim_five")) == null:
			return false
		if WheelLibrary.mesh(spec.build.get("tyre", &"tyre_comfort")) == null:
			return false
	for entry: Array in VehicleCustomization.RIMS + VehicleCustomization.TYRES:
		if WheelLibrary.mesh(entry[1]) == null:
			return false
	return true


func test_categories_other_modules_ask_for_are_answered() -> bool:
	var wanted: Array[StringName] = [
		&"compact",
		&"sedan",
		&"suv",
		&"pickup",
		&"sport",
		&"super",
		&"luxury",
		&"classic",
		&"moto_sport",
		&"moto_urban",
		&"truck",
		&"van",
		&"bus",
		&"taxi",
		&"police",
		&"ambulance",
		&"service",
	]
	for category in wanted:
		if VehicleCatalog.get_spec(category) == null:
			return false
	return VehicleCatalog.get_spec(&"no_such_thing") == null


func test_names_are_unique() -> bool:
	var names: Dictionary = {}
	var models: Dictionary = {}
	for spec in VehicleCatalog.all():
		names[spec.full_name()] = true
		models[spec.build["model"]] = true
	var count := VehicleCatalog.all().size()
	return names.size() == count and models.size() == count


func test_workshop_lists_every_slot_with_a_free_or_priced_option() -> bool:
	var spec := VehicleCatalog.get_spec(&"marujo_travessia")
	var options := VehicleCustomization.options(spec)
	var seen: Dictionary = {}
	for option in options:
		seen[option["slot"]] = true
		if int(option["price"]) < 0 or String(option["name"]) == "":
			return false
	return seen.size() == VehicleCustomization.SLOTS.size() and options.size() > 80


func test_plate_text_survives_packing() -> bool:
	var value := VehicleLook.plate_value("MAR 4K27", 0)
	var text := ""
	for word: float in [value.x, value.y]:
		for place in 4:
			text += VehicleLook.GLYPHS[(int(word) >> (6 * place)) & 63]
	return text == "MAR 4K27"
