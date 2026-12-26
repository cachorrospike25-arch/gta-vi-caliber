extends RefCounted


func test_city_is_flat() -> bool:
	return is_equal_approx(MapLayout.height_at(64.0, 1090.0), MapLayout.CITY_LEVEL)


func test_quay_is_above_water() -> bool:
	return MapLayout.height_at(1600.0, 2300.0) > 3.0


func test_sea_is_below_level() -> bool:
	return MapLayout.height_at(0.0, 3500.0) < -5.0 and MapLayout.is_underwater(0.0, 3500.0)


func test_every_region_is_reachable_by_id() -> bool:
	for region in MapLayout.REGIONS:
		if MapLayout.region_by_id(region["id"]).is_empty():
			return false
	return true


func test_road_graph_is_connected() -> bool:
	var graph := MapLayout.roads()
	var seen := {0: true}
	var queue: Array[int] = [0]
	while not queue.is_empty():
		var node: int = queue.pop_back()
		for id in graph.edges_of_node(node):
			var next := graph.edges[id].other(node)
			if not seen.has(next):
				seen[next] = true
				queue.append(next)
	if seen.size() != graph.nodes.size():
		push_error("connected %d of %d nodes" % [seen.size(), graph.nodes.size()])
	return seen.size() == graph.nodes.size()


func test_roads_are_drivable() -> bool:
	var ok := true
	for edge in MapLayout.roads().edges:
		for i in edge.points.size() - 1:
			var step := edge.points[i + 1] - edge.points[i]
			var grade := absf(step.y) / maxf(Vector2(step.x, step.z).length(), 0.1)
			var limit := 0.32 if edge.type == &"dirt" else 0.16
			if grade > limit or edge.points[i].y < 1.0:
				push_error("%s grade %.2f y %.1f" % [edge.name, grade, edge.points[i].y])
				ok = false
				break
	return ok


func test_lane_is_on_the_right() -> bool:
	var edge := MapLayout.roads().nearest_edge(Vector3(64.0, 5.0, 640.0))
	var forward := edge.direction(10.0)
	var offset := edge.lane_point(true, 0, 10.0) - edge.sample(10.0)
	return forward.cross(Vector3.UP).dot(offset) > 0.5


func test_terrain_matches_road_surface() -> bool:
	for edge in MapLayout.roads().edges:
		var middle := edge.sample(edge.length * 0.5)
		var ground := MapLayout.height_at(middle.x, middle.z)
		if absf(ground - middle.y) > 0.6:
			push_error("%s: road %.2f ground %.2f" % [edge.name, middle.y, ground])
			return false
	return true


func test_route_exists_between_far_towns() -> bool:
	var route := MapLayout.roads().find_route_points(
		Vector3(-3200, 5, 700), Vector3(450, 150, -2750)
	)
	return route.size() > 50
