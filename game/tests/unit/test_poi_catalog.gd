extends RefCounted


func test_ids_are_unique() -> bool:
	var seen := {}
	for poi in PoiCatalog.all():
		if seen.has(poi["id"]):
			return false
		seen[poi["id"]] = true
	return seen.size() > 55


func test_doors_are_dry_and_off_the_road() -> bool:
	var ok := true
	for poi in PoiCatalog.all():
		var door: Vector3 = poi["pos"]
		if poi["id"] == &"shipwreck":
			continue
		if MapLayout.is_underwater(door.x, door.z):
			push_error("%s is under water" % poi["id"])
			ok = false
		if MapLayout.roads().is_on_road(door.x, door.z):
			push_error("%s door is on a road" % poi["id"])
			ok = false
	return ok


func test_buildings_do_not_overlap_roads_or_each_other() -> bool:
	var ok := true
	var placed: Array[Dictionary] = []
	for poi in PoiCatalog.all():
		var size: Vector2 = poi["size"]
		var facing: Vector3 = poi["facing"]
		var centre: Vector3 = poi["pos"] - facing * size.y * 0.5
		if MapLayout.roads().is_on_road(centre.x, centre.z, 2.0):
			push_error("%s sits on a road" % poi["id"])
			ok = false
		for other in placed:
			if (other["c"] as Vector3).distance_to(centre) < 14.0:
				push_error("%s overlaps %s" % [poi["id"], other["id"]])
				ok = false
		placed.append({"id": poi["id"], "c": centre})
	return ok


func test_overnight_hours() -> bool:
	return PoiCatalog.is_open(&"club_neon", 23.0) and not PoiCatalog.is_open(&"club_neon", 12.0)


func test_lots_have_street_access() -> bool:
	var ok := true
	for poi in PoiCatalog.all().slice(0, PoiCatalog.LOTS.size()):
		var door: Vector3 = poi["pos"]
		var edge := MapLayout.roads().nearest_edge(door, 1)
		var gap := door.distance_to(edge.sample(edge.closest_distance(door)))
		if gap > edge.width * 0.5 + edge.sidewalk + 1.0:
			push_error("%s is %.0f m from its street" % [poi["id"], gap])
			ok = false
	return ok
