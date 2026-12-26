class_name Npc
extends CharacterBody3D
## STUB (owner: Characters). One inhabitant. Group "npcs" and "damageable".

signal downed(npc: Npc, by: Node3D)

var profile: CharacterProfile
var rig: CharacterRig
var health: float = 100.0
## &"wander", &"idle", &"talk", &"sit", &"shop", &"flee", &"cower",
## &"fight", &"downed", &"scripted"
var behaviour: StringName = &"wander"


static func create(new_profile: CharacterProfile) -> Npc:
	var npc := Npc.new()
	npc.profile = new_profile
	npc.rig = CharacterFactory.create(new_profile)
	npc.add_child(npc.rig)
	var shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.32
	capsule.height = 1.8
	shape.shape = capsule
	shape.position.y = 0.9
	npc.add_child(shape)
	npc.collision_layer = Layers.NPC
	npc.collision_mask = Layers.WORLD | Layers.VEHICLE
	npc.add_to_group("npcs")
	npc.add_to_group("damageable")
	return npc


## info keys: source (Node3D), kind (StringName), position, direction.
func apply_damage(amount: float, info: Dictionary = {}) -> void:
	if health <= 0.0:
		return
	health = maxf(health - amount, 0.0)
	if health <= 0.0:
		behaviour = &"downed"
		downed.emit(self, info.get("source"))
		Events.npc_downed.emit(self, info.get("source"))


## Missions and police take manual control: disables autonomous behaviour.
func set_scripted(scripted: bool) -> void:
	behaviour = &"scripted" if scripted else &"wander"


## Walks/runs there (pathing handled by the module); await `arrived`.
func go_to(_target: Vector3, _speed: float = 1.5) -> void:
	pass


func say(text: String, seconds: float = 3.0) -> void:
	Events.subtitle.emit("", text, seconds)
