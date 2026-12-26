class_name Hitscan
extends RefCounted
## STUB (owner: Gameplay). Shared shot resolution for player, NPCs, police.
## Equipment is fictional; effects are sparks and flashes, never gore.


## Traces one shot and applies damage to groups "damageable".
## Returns {} on a miss or {"position", "normal", "collider"}.
static func fire(
	shooter: Node3D, origin: Vector3, direction: Vector3, reach: float, damage: float
) -> Dictionary:
	var query := PhysicsRayQueryParameters3D.create(
		origin, origin + direction.normalized() * reach, Layers.HITTABLE
	)
	if shooter is CollisionObject3D:
		query.exclude = [(shooter as CollisionObject3D).get_rid()]
	var hit := shooter.get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty():
		return {}
	var target: Node = hit["collider"]
	if target.is_in_group("damageable"):
		var info := {
			"source": shooter, "kind": &"shot", "position": hit["position"], "direction": direction
		}
		target.call("apply_damage", damage, info)
	return hit
