class_name LedgeProbe
extends RefCounted
## Finds something to vault over or climb onto in front of a body, with rays
## and one capsule test. Costs nothing until the player presses jump.


## max_height: highest ledge reachable from the current pose. Returns {} or
## {top, land, height, over, crouch, collider}; `over` means land is behind
## the obstacle.
static func find(body: PlayerBody, ahead: Vector3, reach: float, max_height: float) -> Dictionary:
	var player := body.player
	var feet := player.global_position
	var wall := _find_wall(player, feet, ahead, PlayerTuning.RADIUS + reach, max_height)
	if wall.is_empty():
		return {}
	var inward: Vector3 = -wall["normal"]
	inward.y = 0.0
	inward = inward.normalized()
	var top := _find_top(player, wall["position"] + inward * 0.12, feet.y, max_height)
	if top.is_empty() or inward.dot(ahead) < 0.45:
		return {}
	var height: float = top["position"].y - feet.y
	# The body must be able to rise straight up beside the ledge.
	if player.test_move(player.global_transform, Vector3.UP * maxf(height - 0.3, 0.0)):
		return {}
	var result := {
		"top": top["position"],
		"height": height,
		"over": false,
		"crouch": false,
		"collider": top["collider"],
		"inward": inward,
	}
	if height <= PlayerTuning.VAULT_MAX:
		var landing := _far_side(body, wall["position"], top["position"], inward, feet.y)
		if landing != Vector3.INF:
			result["over"] = true
			result["land"] = landing
			return result
	return _stand_on(body, result)


## Upper surface of the obstacle when it is flat enough and within reach.
static func _find_top(
	player: Player, over: Vector3, feet_y: float, max_height: float
) -> Dictionary:
	var above := Vector3(over.x, feet_y + max_height + 0.12, over.z)
	var top := _ray(player, above, Vector3(above.x, feet_y + 0.25, above.z))
	if top.is_empty() or top["normal"].y < 0.7:
		return {}
	var height: float = top["position"].y - feet_y
	return top if height >= PlayerTuning.VAULT_MIN and height <= max_height else {}


## Completes a climb onto the obstacle: standing, crouched, or {} if there is
## no room at all.
static func _stand_on(body: PlayerBody, ledge: Dictionary) -> Dictionary:
	var stand: Vector3 = ledge["top"] + ledge["inward"] * (PlayerTuning.RADIUS + 0.08)
	stand.y += 0.02
	ledge["land"] = stand
	if body.fits(stand, PlayerTuning.STAND_HEIGHT):
		return ledge
	ledge["crouch"] = true
	return ledge if body.fits(stand, PlayerTuning.CROUCH_HEIGHT) else {}


static func _find_wall(
	player: Player, feet: Vector3, ahead: Vector3, reach: float, max_height: float
) -> Dictionary:
	var best := {}
	var best_gap := INF
	for height: float in [0.4, 0.75, 1.15, 1.6, 2.05]:
		if height > max_height:
			break
		var from := feet + Vector3.UP * height
		var hit := _ray(player, from, from + ahead * reach)
		if hit.is_empty() or absf(hit["normal"].y) > 0.55:
			continue
		var body := hit["collider"] as RigidBody3D
		if body != null and body.linear_velocity.length() > 2.0:
			continue
		var gap: float = from.distance_squared_to(hit["position"])
		if gap < best_gap:
			best_gap = gap
			best = hit
	return best


## Landing point behind a thin obstacle, or INF when it is deep or blocked.
static func _far_side(
	body: PlayerBody, wall: Vector3, top: Vector3, inward: Vector3, feet_y: float
) -> Vector3:
	var beyond := wall + inward * (0.75 + PlayerTuning.RADIUS)
	beyond.y = top.y + 0.45
	var from := Vector3(wall.x, beyond.y, wall.z) - inward * 0.1
	if not _ray(body.player, from, beyond + inward * PlayerTuning.RADIUS).is_empty():
		return Vector3.INF
	var ground := _ray(body.player, beyond, Vector3(beyond.x, feet_y - 1.4, beyond.z))
	if ground.is_empty() or ground["position"].y > top.y - 0.35 or ground["normal"].y < 0.7:
		return Vector3.INF
	var landing: Vector3 = ground["position"] + Vector3.UP * 0.02
	return landing if body.fits(landing, PlayerTuning.STAND_HEIGHT) else Vector3.INF


static func _ray(player: Player, from: Vector3, to: Vector3) -> Dictionary:
	var query := PhysicsRayQueryParameters3D.create(from, to, Layers.SOLID, [player.get_rid()])
	return player.get_world_3d().direct_space_state.intersect_ray(query)
