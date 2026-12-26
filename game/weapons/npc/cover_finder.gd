class_name CoverFinder
extends RefCounted
## Looks for a spot nearby where a crouched person is hidden from a threat
## but can shoot when standing up. A one-off search of about a hundred short
## rays: call it when somebody decides to move, not every tick.

const DIRECTIONS: int = 14
const RINGS: Array[float] = [0.3, 0.6, 1.0]
const LOW: float = 0.85
const HIGH: float = 1.55
const BODY_RADIUS: float = 0.34
const NEAREST_TO_THREAT: float = 4.5


## Position on the ground, or Vector3.INF when there is nothing useful.
static func find(body: CollisionObject3D, threat: Vector3, radius: float) -> Vector3:
	var space := body.get_world_3d().direct_space_state
	var ignore: Array[RID] = [body.get_rid()]
	var from := body.global_position
	var best := Vector3.INF
	var best_score := -INF
	var turn := randf() * TAU
	for step in DIRECTIONS:
		var angle := turn + TAU * float(step) / float(DIRECTIONS)
		var way := Vector3(cos(angle), 0.0, sin(angle))
		for ring in RINGS:
			var spot := _ground(space, from + way * radius * ring, ignore)
			if spot == Vector3.INF or absf(spot.y - from.y) > 1.6:
				break
			if not _clear(space, from + Vector3.UP * 0.6, spot + Vector3.UP * 0.6, ignore):
				break
			var score := _score(space, spot, threat, ignore)
			score -= from.distance_to(spot) / radius
			if score > best_score and score > 0.0 and _fits(space, spot, ignore):
				best_score = score
				best = spot
	return best


## 0 or less: exposed. Being able to fire back over the top is worth more.
static func _score(
	space: PhysicsDirectSpaceState3D, spot: Vector3, threat: Vector3, ignore: Array[RID]
) -> float:
	var gap := Vector2(spot.x - threat.x, spot.z - threat.z).length()
	if gap < NEAREST_TO_THREAT:
		return 0.0
	var eye := threat + Vector3.UP * HIGH
	if _clear(space, spot + Vector3.UP * LOW, eye, ignore):
		return 0.0
	return 3.0 if _clear(space, spot + Vector3.UP * HIGH, eye, ignore) else 1.6


static func _ground(space: PhysicsDirectSpaceState3D, at: Vector3, ignore: Array[RID]) -> Vector3:
	var query := PhysicsRayQueryParameters3D.create(
		at + Vector3.UP * 1.6, at + Vector3.DOWN * 2.2, Layers.WORLD | Layers.PROP, ignore
	)
	var hit := space.intersect_ray(query)
	if hit.is_empty() or (hit["normal"] as Vector3).y < 0.75:
		return Vector3.INF
	return hit["position"]


static func _clear(
	space: PhysicsDirectSpaceState3D, from: Vector3, to: Vector3, ignore: Array[RID]
) -> bool:
	var query := PhysicsRayQueryParameters3D.create(from, to, Layers.SOLID, ignore)
	return space.intersect_ray(query).is_empty()


static func _fits(space: PhysicsDirectSpaceState3D, spot: Vector3, ignore: Array[RID]) -> bool:
	var shape := CapsuleShape3D.new()
	shape.radius = BODY_RADIUS
	shape.height = 1.1
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	query.transform.origin = spot + Vector3.UP * 0.68
	query.collision_mask = Layers.SOLID | Layers.NPC
	query.exclude = ignore
	return space.intersect_shape(query, 1).is_empty()
