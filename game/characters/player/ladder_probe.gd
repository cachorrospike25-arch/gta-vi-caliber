class_name LadderProbe
extends RefCounted
## Finds ladders: Area3D nodes in the group "ladders" whose -Z points at the
## wall and whose box covers the ladder from the lowest to the highest rung.


## {} or {inward, line, top, bottom, area} for the ladder touching the player.
static func find(player: Player) -> Dictionary:
	var query := PhysicsShapeQueryParameters3D.new()
	var probe := SphereShape3D.new()
	probe.radius = 0.35
	query.shape = probe
	query.collide_with_areas = true
	query.collide_with_bodies = false
	query.collision_mask = Layers.WORLD | Layers.INTERACTABLE
	var space := player.get_world_3d().direct_space_state
	for height: float in [0.9, 0.1]:
		query.transform = Transform3D(
			Basis.IDENTITY, player.global_position + Vector3.UP * height
		)
		for hit in space.intersect_shape(query, 6):
			var area := hit["collider"] as Area3D
			if area != null and area.is_in_group("ladders"):
				return describe(area)
	return {}


static func describe(area: Area3D) -> Dictionary:
	var low := INF
	var high := -INF
	var centre := area.global_position
	for child in area.get_children():
		var node := child as CollisionShape3D
		if node == null or not node.shape is BoxShape3D:
			continue
		var half := (node.shape as BoxShape3D).size.y * 0.5 * node.global_basis.get_scale().y
		low = minf(low, node.global_position.y - half)
		high = maxf(high, node.global_position.y + half)
		centre = node.global_position
	if low == INF:
		low = centre.y - 2.0
		high = centre.y + 2.0
	var inward := -area.global_basis.z
	inward.y = 0.0
	return {
		"inward": inward.normalized(),
		"line": centre + inward.normalized() * 0.1,
		"top": high,
		"bottom": low,
		"area": area,
	}
