class_name NpcBridge
extends RefCounted
## Every call from missions and police to a person's body goes through here:
## one place that copes with what the Characters module offers.


static func act(npc: Npc, action: StringName) -> void:
	if is_instance_valid(npc) and is_instance_valid(npc.rig):
		npc.rig.play_action(action)


static func speak(npc: Npc, talking: bool, mood: StringName) -> void:
	if not is_instance_valid(npc) or not is_instance_valid(npc.rig):
		return
	npc.rig.set_talking(talking)
	npc.rig.set_expression(mood)


## The player's visible body, when the Gameplay module exposes one.
static func hero_rig() -> CharacterRig:
	if not MissionHero.is_real():
		return null
	return Game.player.get("rig") as CharacterRig


## Real NPCs walk by themselves after go_to(). The greybox one has no
## movement at all, so this slides it: only used by builds without the
## Characters module.
static func move_stub(npc: Npc, target: Vector3, speed: float, delta: float) -> void:
	if npc.has_method("_physics_process") or speed <= 0.0:
		return
	var goal := Vector3(target.x, npc.global_position.y, target.z)
	if npc.global_position.distance_to(goal) < 0.4:
		return
	npc.rotation.y = MissionPlace.yaw_toward(npc.global_position, goal)
	npc.global_position = npc.global_position.move_toward(goal, speed * delta)
	var from := npc.global_position + Vector3.UP * 2.0
	var query := PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * 6.0, Layers.WORLD)
	var hit := npc.get_world_3d().direct_space_state.intersect_ray(query)
	if not hit.is_empty():
		npc.global_position.y = hit["position"].y


## Clear line between two points at eye height; vehicles and walls block.
static func can_see(stage_node: Node3D, from: Vector3, to: Vector3, skip: Array[RID] = []) -> bool:
	if stage_node == null or not stage_node.is_inside_tree():
		return true
	var query := PhysicsRayQueryParameters3D.create(from, to, Layers.WORLD | Layers.PROP, skip)
	return stage_node.get_world_3d().direct_space_state.intersect_ray(query).is_empty()
