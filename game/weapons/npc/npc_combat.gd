class_name NpcCombat
extends Node
## Lets police and hostile people fight: turns to the target, aims, fires in
## bursts, reloads and misses like a person, or swings a tool up close.
## Walking stays with whoever owns the NPC; wanted_distance(), wants_cover()
## and find_cover() say where it would like to be.
##   var gun := NpcCombat.attach(npc, &"maresia", 0.5)
##   gun.engage(Game.player)

signal fired(hit: Dictionary)
signal reloading

const SIGHT_RANGE: float = 75.0
const SIGHT_SECONDS: float = 0.2
const EYE_HEIGHT: float = 1.55
const TURN_RATE: float = 8.0
## Moving faster than this it only runs.
const SHOOT_SPEED: float = 3.0
## The player faces several of them; full damage would be unfair.
const DAMAGE_SHARE: float = 0.55
const EXPOSED_SECONDS: float = 3.0
const WIND_UP: float = 0.36
const DISTANCES: Dictionary = {&"scatter": 7.0, &"melee": 1.2, &"net": 10.0, &"pulse": 9.0}

var npc: CharacterBody3D
var target: Node3D = null
var clip: int = 0
## Where the target was when last in view; Vector3.INF before that.
var last_seen: Vector3 = Vector3.INF
## Off when the owner turns the body itself.
var turns_body: bool = true
## Ammunition left on the ground when it goes down.
var drops_ammo: bool = true

var _item: ItemDef = null
var _data: Dictionary = MeleeBehaviour.FISTS
var _mind: Marksman
var _held: HeldItem = null
var _sees: bool = false
var _sight_left: float = 0.0
var _reload_left: float = 0.0
var _stunned: float = 0.0
var _since_hurt: float = 100.0
var _known_health: float = 0.0
var _swing: float = -1.0
var _pause: float = 0.0


## equipment: an item id, or &"" for bare hands. skill 0..1.
static func attach(owner_npc: CharacterBody3D, equipment: StringName, skill := 0.5) -> NpcCombat:
	var combat := of(owner_npc)
	if combat == null:
		combat = NpcCombat.new()
		combat.name = "NpcCombat"
		combat.npc = owner_npc
		combat.set_physics_process(false)
		owner_npc.add_child(combat)
	combat._arm(ItemDb.get_item(equipment), skill)
	return combat


static func of(person: Node) -> NpcCombat:
	return person.get_node_or_null(^"NpcCombat") as NpcCombat if person != null else null


func _arm(item: ItemDef, skill: float) -> void:
	_item = item
	_data = item.data if item != null else MeleeBehaviour.FISTS
	_mind = Marksman.new(skill, _data, hash(get_instance_id()))
	clip = int(_data.get("clip", 0))
	_show_item(null)
	if target != null:
		_show_item(_item)


func engage(new_target: Node3D) -> void:
	if new_target == target or not _is_able():
		return
	target = new_target
	_sees = false
	_sight_left = randf() * SIGHT_SECONDS
	_known_health = _health_of(npc)
	_show_item(_item)
	_rig_action(&"equip")
	set_physics_process(true)


func disengage() -> void:
	target = null
	_sees = false
	_swing = -1.0
	_reload_left = 0.0
	set_physics_process(false)
	_show_item(null)
	var rig := _rig()
	if rig != null:
		rig.set_aim(0.0, 0.0, &"none")


## Reeling (net, sonic buoy): no aiming, no shooting; owners should stop it.
func stun(seconds: float) -> void:
	_stunned = maxf(_stunned, seconds)
	_swing = -1.0


# --- questions ---------------------------------------------------------------


func can_see_target() -> bool:
	return _sees


func is_stunned() -> bool:
	return _stunned > 0.0


func is_reloading() -> bool:
	return _reload_left > 0.0


func is_melee() -> bool:
	return _data["class"] == &"melee"


## Metres it would like to keep from the target.
func wanted_distance() -> float:
	if DISTANCES.has(_data["class"]):
		return DISTANCES[_data["class"]]
	return clampf(float(_data["range"]) * 0.2, 8.0, 30.0)


## Hurt a moment ago, reloading in the open or nearly down.
func wants_cover() -> bool:
	if target == null or is_melee() or not _sees:
		return false
	return is_reloading() or _since_hurt < EXPOSED_SECONDS or _health_of(npc) < 40.0


func find_cover(radius: float = 14.0) -> Vector3:
	if not is_instance_valid(target):
		return Vector3.INF
	return CoverFinder.find(npc, target.global_position, radius)


# --- tick --------------------------------------------------------------------


func _physics_process(delta: float) -> void:
	if not _is_able():
		_go_down()
		return
	if not is_instance_valid(target) or _is_down(target):
		disengage()
		return
	_since_hurt += delta
	var health := _health_of(npc)
	if health < _known_health:
		_since_hurt = 0.0
		_mind.rattle()
	_known_health = health
	_pause = maxf(_pause - delta, 0.0)
	if _stunned > 0.0:
		_stunned -= delta
		return
	_look(delta)
	_face(delta)
	if is_melee():
		_tick_melee(delta)
	else:
		_tick_gun(delta)


func _look(delta: float) -> void:
	_sight_left -= delta
	if _sight_left > 0.0:
		return
	_sight_left = SIGHT_SECONDS
	var body := _hit_body()
	var from := _eye()
	var to := _aim_point()
	_sees = from.distance_to(to) < SIGHT_RANGE
	if _sees:
		var ignore: Array[RID] = [npc.get_rid()]
		if body is CollisionObject3D:
			ignore.append((body as CollisionObject3D).get_rid())
		_sees = Hitscan.is_clear(from, to, npc.get_world_3d(), ignore)
	if _sees:
		last_seen = target.global_position


func _face(delta: float) -> void:
	var to := (_aim_point() if _sees else last_seen) - npc.global_position
	if not to.is_finite():
		return
	var flat := Vector3(to.x, 0.0, to.z)
	if turns_body and flat.length() > 0.3 and _speed_of(npc) < SHOOT_SPEED:
		var wanted := PlayerMotion.yaw_of(flat.normalized())
		var share := 1.0 - exp(-TURN_RATE * delta)
		npc.rotation.y = lerp_angle(npc.rotation.y, wanted, share)
	var rig := _rig()
	if rig != null:
		var height := to.y - EYE_HEIGHT
		var weight := 0.0 if is_reloading() or is_melee() else 1.0
		rig.set_aim(weight, atan2(height, flat.length()), _data["grip"])


func _tick_gun(delta: float) -> void:
	if _reload_left > 0.0:
		_reload_left -= delta
		if _reload_left <= 0.0:
			clip = int(_data["clip"])
		return
	if clip <= 0:
		_reload_left = float(_data["reload"]) * lerpf(1.7, 1.1, _mind.skill)
		reloading.emit()
		_rig_action(&"reload")
		Sound.play_at(&"reload", npc.global_position, -4.0)
		return
	var close := npc.global_position.distance_to(target.global_position) < float(_data["range"])
	var steady := close and _speed_of(npc) < SHOOT_SPEED and _is_facing()
	if _mind.tick(delta, _sees, steady) and _line_is_free():
		_shoot()


func _is_facing() -> bool:
	var to := target.global_position - npc.global_position
	var forward := -npc.global_basis.z
	return rad_to_deg(forward.angle_to(Vector3(to.x, forward.y, to.z))) < 25.0


## Nobody else stands between the muzzle and the target.
func _line_is_free() -> bool:
	var query := PhysicsRayQueryParameters3D.create(
		_eye(), _aim_point(), Layers.PLAYER | Layers.NPC, [npc.get_rid()]
	)
	var hit := npc.get_world_3d().direct_space_state.intersect_ray(query)
	return hit.is_empty() or hit["collider"] == target


func _shoot() -> void:
	clip -= 1
	var origin := _eye() + Vector3.DOWN * 0.15
	var low := target is Player and (target as Player).is_crouching()
	var error := _mind.error(_speed_of(target), low)
	var aim := _aim_point() - origin
	var muzzle := _muzzle(aim.normalized())
	var glow: Color = _data["glow"]
	CombatFx.muzzle_flash(muzzle, aim.normalized(), glow)
	Sound.play_at(_data["sound"], muzzle)
	CombatNoise.shot(npc, npc.global_position)
	_rig_action(&"fire")
	if _data["class"] in [&"flare", &"net"]:
		Payloads.launch(_item, npc, muzzle, _scattered(aim, error * 0.5))
		return
	var hit := {}
	for _i in int(_data.get("pellets", 1)):
		var spread := error * 0.6 + float((_data["spread"] as Vector2).x)
		var result := _trace(origin, _scattered(aim, spread), muzzle)
		if float(result.get("damage", 0.0)) >= float(hit.get("damage", 0.0)):
			hit = result
	if _data["class"] == &"pulse":
		Payloads.pulse(hit.get("position", _aim_point()), npc, _data)
	fired.emit(hit)


func _trace(origin: Vector3, ahead: Vector3, muzzle: Vector3) -> Dictionary:
	var damage := float(_data["damage"]) * DAMAGE_SHARE
	var options := {"weapon": _item.id, "muzzle": muzzle}
	return Hitscan.fire(npc, origin, ahead, _data["range"], damage, options)


static func _scattered(aim: Vector3, angle: float) -> Vector3:
	return WeaponMath.in_cone(aim, angle, randf(), randf())


# --- up close ----------------------------------------------------------------


## A visible wind-up, so a guard or a dodge is always possible.
func _tick_melee(delta: float) -> void:
	var to := target.global_position - npc.global_position
	if _swing >= 0.0:
		_swing += delta
		if _swing >= WIND_UP:
			_swing = -1.0
			_pause = lerpf(1.7, 0.8, _mind.skill) * randf_range(0.8, 1.25)
			_land(to)
		return
	var reach := float(_data["range"]) + 0.3
	if _pause <= 0.0 and _sees and Vector2(to.x, to.z).length() < reach and absf(to.y) < 1.4:
		_swing = 0.0
		_rig_action(&"punch" if _item == null else &"swing")
		Sound.play_at(_data["sound"], npc.global_position, -4.0)


func _land(to: Vector3) -> void:
	var forward := -npc.global_basis.z
	if not WeaponMath.in_swing(forward, to, _data["range"], _data["arc"], 0.34):
		return
	var info := {
		"source": npc,
		"kind": &"melee",
		"position": target.global_position + Vector3.UP * 1.2,
		"direction": Vector3(to.x, 0.0, to.z).normalized(),
	}
	if target.has_method(&"apply_damage"):
		target.call(&"apply_damage", float(_data["damage"]) * 0.8, info)
	Sound.play_at(&"punch", target.global_position)
	fired.emit({"collider": target, "position": info["position"], "damage": _data["damage"]})


# --- bodies ------------------------------------------------------------------


func _is_able() -> bool:
	return is_instance_valid(npc) and npc.is_inside_tree() and _health_of(npc) > 0.0


func _go_down() -> void:
	var was_armed := _item != null and _data.has("ammo") and drops_ammo
	disengage()
	if was_armed and is_instance_valid(npc) and npc.is_inside_tree():
		PickupManager.drop(_data["ammo"], randi_range(3, int(_data["clip"])), npc)
	_item = null
	_data = MeleeBehaviour.FISTS


static func _health_of(person: Node) -> float:
	return float(person.get("health")) if &"health" in person else 1.0


static func _is_down(person: Node3D) -> bool:
	if person is Player:
		return (person as Player).is_down()
	return _health_of(person) <= 0.0


static func _speed_of(person: Node3D) -> float:
	if person is Player and (person as Player).vehicle != null:
		return (person as Player).vehicle.linear_velocity.length()
	if person is RigidBody3D:
		return (person as RigidBody3D).linear_velocity.length()
	return (person as CharacterBody3D).velocity.length() if person is CharacterBody3D else 0.0


## What a shot at the target runs into: the person or the vehicle around it.
func _hit_body() -> Node3D:
	if target is Player and (target as Player).vehicle != null:
		return (target as Player).vehicle
	return target


func _aim_point() -> Vector3:
	var body := _hit_body()
	if body is Vehicle:
		return body.global_position + Vector3.UP * 0.9
	if body is Player:
		return body.global_position + Vector3.UP * (body as Player).body.height() * 0.64
	return body.global_position + Vector3.UP * 1.15


func _eye() -> Vector3:
	return npc.global_position + Vector3.UP * EYE_HEIGHT


func _muzzle(ahead: Vector3) -> Vector3:
	if is_instance_valid(_held) and _held.is_inside_tree():
		var at := _held.muzzle_position()
		if at.distance_to(_eye()) < 2.0:
			return at
	return _eye() + Vector3.DOWN * 0.2 + ahead * 0.6


func _rig() -> CharacterRig:
	return npc.get("rig") as CharacterRig if &"rig" in npc else null


func _rig_action(action: StringName) -> void:
	var rig := _rig()
	if rig != null:
		rig.play_action(action)


func _show_item(item: ItemDef) -> void:
	var rig := _rig()
	if is_instance_valid(_held):
		if rig != null:
			rig.hold(null)
		_held.queue_free()
	_held = null
	if item != null and rig != null:
		_held = HeldItem.new(item)
		_held.pose(1.0)
		rig.hold(_held)


func _exit_tree() -> void:
	if is_instance_valid(_held) and not _held.is_inside_tree():
		_held.queue_free()
