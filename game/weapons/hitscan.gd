class_name Hitscan
extends RefCounted
## Shared shot resolution for player, NPCs and police. Equipment is
## fictional; effects are sparks, dust and light, never gore.


## Traces one shot, applies damage to the group "damageable" and shows tracer
## and impact. Returns {} on a miss or {"position", "normal", "collider",
## "damage", "critical"}.
##
## options:
##   weapon: StringName   equipment id: falloff, tracer colour, push
##   muzzle: Vector3      where the tracer starts (default: origin)
##   silent: bool         no tracer, no impact effect
##   kind: StringName     damage kind (default &"shot")
##   exclude: Array[RID]  more bodies to ignore
static func fire(
	shooter: Node3D,
	origin: Vector3,
	direction: Vector3,
	reach: float,
	damage: float,
	options: Dictionary = {}
) -> Dictionary:
	var ahead := direction.normalized()
	var hit := _trace(shooter, origin, ahead, reach, options.get("exclude", []))
	var data := _equipment(options.get("weapon", &""))
	var finish: Vector3 = hit.get("position", origin + ahead * reach)
	if not options.get("silent", false):
		var glow: Color = data.get("glow", Color(0.8, 0.9, 1.0))
		CombatFx.tracer(options.get("muzzle", origin), finish, glow)
	if hit.is_empty():
		return {}
	var target: Node = hit["collider"]
	var dealt := WeaponMath.damage_at(data, damage, origin.distance_to(finish))
	hit["critical"] = false
	if target.is_in_group("damageable"):
		if target is Vehicle:
			dealt *= WeaponMath.VEHICLE_SCALE
		elif target is CharacterBody3D:
			hit["critical"] = _is_critical(target as CharacterBody3D, finish)
			dealt *= WeaponMath.CRITICAL_SCALE if hit["critical"] else 1.0
		var info := {
			"source": shooter,
			"kind": options.get("kind", &"shot"),
			"position": finish,
			"direction": ahead,
			"weapon": options.get("weapon", &""),
			"critical": hit["critical"],
		}
		target.call("apply_damage", dealt, info)
	else:
		dealt = 0.0
	hit["damage"] = dealt
	_push(target, finish, ahead, float(data.get("push", 1.5)))
	if not options.get("silent", false):
		CombatFx.impact(target, finish, hit["normal"], ahead)
	return hit


## Nothing solid between two points? Smoke blocks sight too.
static func is_clear(from: Vector3, to: Vector3, world: World3D, ignore: Array[RID] = []) -> bool:
	if SmokeCloud.blocks(from, to):
		return false
	var query := PhysicsRayQueryParameters3D.create(from, to, Layers.SOLID, ignore)
	return world.direct_space_state.intersect_ray(query).is_empty()


static func _trace(
	shooter: Node3D, origin: Vector3, ahead: Vector3, reach: float, exclude: Array
) -> Dictionary:
	var query := PhysicsRayQueryParameters3D.create(origin, origin + ahead * reach, Layers.HITTABLE)
	var ignored: Array[RID] = []
	ignored.assign(exclude)
	if shooter is CollisionObject3D:
		ignored.append((shooter as CollisionObject3D).get_rid())
	if shooter is Player and (shooter as Player).vehicle != null:
		ignored.append((shooter as Player).vehicle.get_rid())
	query.exclude = ignored
	return shooter.get_world_3d().direct_space_state.intersect_ray(query)


static func _equipment(id: StringName) -> Dictionary:
	if id == &"":
		return {}
	var item := ItemDb.get_item(id)
	return item.data if item != null else {}


static func _is_critical(body: CharacterBody3D, at: Vector3) -> bool:
	var tall := 1.8
	if body is Player:
		tall = (body as Player).body.height()
	elif body is Npc and (body as Npc).profile != null:
		tall *= (body as Npc).profile.height
	return WeaponMath.is_critical(at.y - body.global_position.y, tall)


static func _push(target: Node, at: Vector3, ahead: Vector3, strength: float) -> void:
	var prop := target as RigidBody3D
	if prop == null or prop is Vehicle or prop.freeze:
		return
	prop.apply_impulse(ahead * strength * minf(prop.mass, 12.0) * 0.4, at - prop.global_position)
