class_name Payloads
extends RefCounted
## What launched and thrown things do when they arrive, and the non-lethal
## states they cause (stunned, netted, stalled engines).

const FLARE_SPEED: float = 52.0
const NET_SPEED: float = 25.0
const PULSE_RADIUS: float = 4.5


## Sends the projectile of an item on its way.
static func launch(item: ItemDef, source: CollisionObject3D, from: Vector3, ahead: Vector3) -> void:
	var projectile := Projectile.new()
	projectile.source = source
	CombatFx.world(source).add_child(projectile)
	match item.data["class"]:
		&"flare":
			_launch_flare(item, projectile, from, ahead)
		&"net":
			_launch_net(item, projectile, from, ahead)
		_:
			_launch_can(item, projectile, from, ahead)


static func _launch_flare(item: ItemDef, shell: Projectile, from: Vector3, ahead: Vector3) -> void:
	var light := FlareLight.new(item.data["glow"])
	shell.add_child(light)
	shell.gravity = 3.5
	shell.launch(from, ahead.normalized() * FLARE_SPEED)
	shell.struck.connect(
		func(hit: Dictionary) -> void:
			_strike(hit, shell.source, item)
			_dazzle(hit["position"], shell.source, 4.0, 1.4)
			light.settle(hit)
			shell.queue_free()
	)


static func _launch_net(item: ItemDef, shell: Projectile, from: Vector3, ahead: Vector3) -> void:
	var net := NetSnare.new()
	shell.add_child(net)
	shell.gravity = 6.0
	shell.points_ahead = true
	shell.launch(from, ahead.normalized() * NET_SPEED)
	shell.struck.connect(
		func(hit: Dictionary) -> void:
			var victim := hit["collider"] as Node3D
			if victim is CharacterBody3D:
				_strike(hit, shell.source, item)
				net.wrap(victim, item.data["hold"])
				immobilize(victim, item.data["hold"])
				_tell_controller(shell.source, victim)
			else:
				net.lie_down(hit["position"], hit["normal"])
			shell.queue_free()
	)


static func _launch_can(item: ItemDef, can: Projectile, from: Vector3, ahead: Vector3) -> void:
	can.add_child(ItemModels.create(item))
	can.bounce = 0.35
	can.fuse = item.data["fuse"]
	can.spin = Vector3(9.0, 2.0, 5.0)
	can.launch(from, WeaponMath.throw_velocity(ahead, item.data["speed"]))
	var source := can.source
	can.finished.connect(
		func(at: Vector3) -> void:
			if item.data["payload"] == &"smoke":
				smoke(at, source)
			else:
				sonic(at, source, item.data)
	)


static func _strike(hit: Dictionary, source: Node3D, item: ItemDef) -> void:
	var body: Node = hit["collider"]
	if not body.is_in_group("damageable"):
		return
	var info := {
		"source": source,
		"kind": &"shot",
		"position": hit["position"],
		"direction": hit["direction"],
		"weapon": item.id,
	}
	var scale := WeaponMath.VEHICLE_SCALE if body is Vehicle else 1.0
	body.call("apply_damage", float(item.data["damage"]) * scale, info)
	_tell_controller(source, body as Node3D)


static func _tell_controller(source: Node3D, body: Node3D) -> void:
	if source is Player:
		(source as Player).equipment.report_hit({"collider": body})


# --- area effects ------------------------------------------------------------


static func smoke(at: Vector3, source: Node3D) -> void:
	var cloud := SmokeCloud.new()
	CombatFx.world(source).add_child(cloud)
	cloud.global_position = at
	Sound.play_at(&"smoke_pop", at)


## Stuns everyone in earshot who is not behind a wall.
static func sonic(at: Vector3, source: Node3D, data: Dictionary) -> void:
	var radius: float = data["radius"]
	CombatFx.ring(at, radius, data["glow"], 0.55)
	Sound.play_at(&"flash_pop", at, 4.0)
	Events.danger_raised.emit(at, 40.0, 1.0)
	_dazzle(at, source, radius, data["stun"])
	if Game.player != null:
		Game.player.camera.shake_at(at, 0.9, radius * 2.2)
	if source is Player and CombatNoise.has_witness(source, at, 30.0):
		CombatNoise.crime(source, &"assault", at, 2)


## Kills engines and electronics around a point for a few seconds.
static func pulse(at: Vector3, source: Node3D, data: Dictionary) -> void:
	CombatFx.ring(at, PULSE_RADIUS, data["glow"], 0.45)
	CombatFx.sparks(at, Vector3.UP, 1.4)
	for body in _bodies_within(source, at, PULSE_RADIUS, Layers.VEHICLE | Layers.WORLD):
		if body is Vehicle:
			stall(body as Vehicle, data["stall"])
			_tell_controller(source, body)
	_dazzle(at, source, PULSE_RADIUS * 0.7, 1.5)


static func _dazzle(at: Vector3, source: Node3D, radius: float, seconds: float) -> void:
	for body in _bodies_within(source, at, radius, Layers.NPC):
		var chest := body.global_position + Vector3.UP * 1.2
		if Hitscan.is_clear(at + Vector3.UP * 0.3, chest, body.get_world_3d()):
			var gap := body.global_position.distance_to(at)
			stun(body, seconds * lerpf(1.0, 0.5, clampf(gap / radius, 0.0, 1.0)))


static func _bodies_within(source: Node3D, at: Vector3, radius: float, mask: int) -> Array[Node3D]:
	var shape := SphereShape3D.new()
	shape.radius = radius
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	query.transform = Transform3D(Basis.IDENTITY, at)
	query.collision_mask = mask
	var found: Array[Node3D] = []
	for hit in source.get_world_3d().direct_space_state.intersect_shape(query, 24):
		var body := hit["collider"] as Node3D
		if body != null and body not in found:
			found.append(body)
	return found


# --- states ------------------------------------------------------------------


## Reeling for a moment: cannot act, does not fall.
static func stun(victim: Node3D, seconds: float) -> void:
	if victim == null or victim is Player:
		return
	var fighter := NpcCombat.of(victim)
	if fighter != null:
		fighter.stun(seconds)
	if victim.has_method(&"stun"):
		victim.call(&"stun", seconds)
	else:
		_freeze_npc(victim, seconds)
		if &"rig" in victim and victim.get("rig") is CharacterRig:
			(victim.get("rig") as CharacterRig).play_action(&"stumble")


## Held in place (net). Can still look around and complain.
static func immobilize(victim: Node3D, seconds: float) -> void:
	var fighter := NpcCombat.of(victim)
	if fighter != null:
		fighter.stun(seconds)
	if victim is Player:
		(victim as Player).change_state(&"knock", {"light": true, "velocity": Vector3.ZERO})
	elif victim.has_method(&"immobilize"):
		victim.call(&"immobilize", seconds)
	else:
		_freeze_npc(victim, seconds)


## For NPC builds without stun(): borrow the scripted mode for the duration.
## A person a mission already controls is left alone.
static func _freeze_npc(victim: Node3D, seconds: float) -> void:
	if not victim.has_method(&"set_scripted") or victim.get("behaviour") == &"scripted":
		return
	victim.call(&"set_scripted", true)
	victim.set("velocity", Vector3.ZERO)
	var timer := victim.get_tree().create_timer(seconds, false)
	timer.timeout.connect(_release_npc.bind(victim.get_instance_id()))


## By id: the person may have left the world while the clock ran.
static func _release_npc(id: int) -> void:
	var victim := instance_from_id(id) as Node3D if is_instance_id_valid(id) else null
	if victim != null and victim.get("behaviour") == &"scripted":
		victim.call(&"set_scripted", false)


static func stall(car: Vehicle, seconds: float) -> void:
	if car.has_method(&"stall"):
		car.call(&"stall", seconds)
		return
	var brake := car.get_node_or_null(^"EngineStall") as EngineStall
	if brake == null:
		brake = EngineStall.new()
		brake.name = "EngineStall"
		car.add_child(brake)
	brake.left = maxf(brake.left, seconds)
