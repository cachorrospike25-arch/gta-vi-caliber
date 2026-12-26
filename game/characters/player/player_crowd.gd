class_name PlayerCrowd
extends RefCounted
## People in the way: the player shoulders through a crowd instead of
## walking through bodies. Both give way a little; running into somebody
## makes them stumble.

const PERSONAL_SPACE: float = 0.66
const NPC_SHARE: float = 0.65
const BUMP_SPEED: float = 5.0
const BUMP_PAUSE: float = 1.5
const MAX_PEOPLE: int = 6

## Slows the player while pressed against somebody; 1 = free.
var drag: float = 1.0

var _player: Player
var _query: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
var _bumped: Dictionary = {}


func _init(player: Player) -> void:
	_player = player
	var shape := CylinderShape3D.new()
	shape.radius = PERSONAL_SPACE - 0.3
	shape.height = 1.4
	_query.shape = shape
	_query.collision_mask = Layers.NPC


func tick() -> void:
	drag = 1.0
	var at := _player.global_position
	_query.transform.origin = at + Vector3.UP * 0.9
	var space := _player.get_world_3d().direct_space_state
	for hit in space.intersect_shape(_query, MAX_PEOPLE):
		var person := hit["collider"] as CharacterBody3D
		if person == null or float(person.get("health")) <= 0.0:
			continue
		var offset := person.global_position - at
		offset.y = 0.0
		var gap := offset.length()
		var away := offset / gap if gap > 0.02 else PlayerMotion.forward_of(_player.facing)
		var overlap := PERSONAL_SPACE - gap
		if overlap <= 0.0:
			continue
		person.move_and_collide(away * overlap * NPC_SHARE)
		_player.move_and_collide(-away * overlap * (1.0 - NPC_SHARE))
		var closing := _player.velocity.dot(away)
		if closing > 0.0:
			drag = minf(drag, 0.6)
		if closing > BUMP_SPEED:
			_bump(person, away)


## Running into somebody: they reel, the camera feels it, once per person.
func _bump(person: CharacterBody3D, away: Vector3) -> void:
	var now := float(Engine.get_physics_frames()) / float(Engine.physics_ticks_per_second)
	var id := person.get_instance_id()
	if now - float(_bumped.get(id, -100.0)) < BUMP_PAUSE:
		return
	if _bumped.size() > 32:
		_bumped.clear()
	_bumped[id] = now
	_player.velocity -= away * _player.velocity.dot(away) * 0.55
	_player.camera.shake(0.12)
	Sound.play_at(&"body_fall", person.global_position, -12.0)
	if person.has_method(&"bump"):
		person.call(&"bump", away * 2.0)
	elif &"rig" in person and person.get("rig") is CharacterRig:
		(person.get("rig") as CharacterRig).play_action(&"stumble")
