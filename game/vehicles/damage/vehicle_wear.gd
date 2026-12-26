class_name VehicleWear
extends RefCounted
## Everything that goes wrong with a vehicle and shows: dents, scratches,
## dirt, broken lamps and glass, loose panels, smoke, fire and the end.

const SMOKE_AT: float = 0.42
const BURN_SECONDS: float = 7.5
const HANG_AT: float = 0.45
const FALL_AT: float = 1.0
const BLAST_RADIUS: float = 7.5

var vehicle: Vehicle
## Radians the steering pulls to one side because of a bent front corner.
var pull: float = 0.0
var dents: Array[Vector4] = []
var dirt: float = 0.0
var scratches: float = 0.0
var burnt: float = 0.0
var cracked: float = 0.0
var glass_gone: float = 0.0
## Panel -> 0 firm .. 1 off.
var loose: Dictionary = {}
var exploded: bool = false

var _burning: float = -1.0
var _smoke: GPUParticles3D = null
var _fire: GPUParticles3D = null
var _contact: Vector3 = Vector3.INF
var _quiet: float = 0.0
var _people: VehiclePeople
var _help: Interactable = null
var _sent_wear: Vector4 = Vector4(-1, 0, 0, 0)


func _init(owner: Vehicle) -> void:
	vehicle = owner
	_people = VehiclePeople.new(owner)


## Contact point of this tick, from the physics engine (global).
func note_contact(at: Vector3) -> void:
	_contact = at


func is_burning() -> bool:
	return _burning >= 0.0


# --- taking damage ------------------------------------------------------------------------


## A sudden velocity change (global, m/s) in one tick.
func crash(change: Vector3) -> void:
	var strength := change.length()
	var size := vehicle.spec.size
	var local := vehicle.global_basis.inverse() * change
	var point := DentMath.impact_point(local, size)
	if _contact != Vector3.INF:
		var seen := vehicle.global_transform.affine_inverse() * _contact
		if absf(seen.x) < size.x * 0.75 and absf(seen.z) < size.z * 0.62 and seen.y > 0.1:
			point = seen
		_contact = Vector3.INF
	var at := vehicle.global_transform * point
	_bruise(point, strength)
	_lose_health(DentMath.crash_cost(strength, Vehicle.CRASH_CHANGE), {"kind": &"vehicle"})
	vehicle.crashed.emit(strength, at)
	if _quiet <= 0.0:
		_quiet = 0.22
		var big := strength > 7.0
		var volume := clampf(strength * 1.4 - 16.0, -14.0, 3.0)
		Sound.play_at(&"crash_big" if big else &"crash_small", at, volume)
		var out := (at - vehicle.global_position).normalized()
		VehicleFx.spawn(
			&"sparks_big" if big else &"sparks", at, out, clampf(strength / 8.0, 0.4, 2.0)
		)
		if big:
			VehicleFx.spawn(&"debris", at, out, 1.0)
	_shake_driver(strength)


## Bullets, blows and blasts. info: source, kind, position, direction.
func take(amount: float, info: Dictionary) -> void:
	var kind: StringName = info.get("kind", &"")
	var size := vehicle.spec.size
	if info.has("position"):
		var point: Vector3 = vehicle.global_transform.affine_inverse() * info["position"]
		if kind == &"explosion":
			point = point.clamp(-size * 0.5, size * Vector3(0.5, 0.9, 0.5))
			_bruise(point, 6.0 + amount * 0.08)
		else:
			_nick(point, amount)
	scratches = minf(scratches + amount * 0.003, 1.0)
	_lose_health(amount, info)


## Dents, lamps, panels and glass for an impact at `point` (vehicle space).
func _bruise(point: Vector3, strength: float) -> void:
	var size := vehicle.spec.size
	dents = DentMath.add_dent(dents, point, DentMath.depth_for(strength))
	vehicle.visual.set_dents(dents)
	scratches = minf(scratches + strength * 0.022, 1.0)
	if strength > 4.0:
		var lamp := DentMath.lamp_at(point, size)
		if lamp >= 0 and vehicle.lamps.broken[lamp] < 0.5:
			vehicle.lamps.break_lamp(lamp)
			VehicleFx.spawn(&"glass", vehicle.global_transform * point)
	if strength > 6.5:
		_crack_glass(0.35 if strength < 12.0 else 0.8, vehicle.global_transform * point)
	var hits := DentMath.loosened(point, size, strength)
	for part: StringName in hits:
		_loosen(part, hits[part])
	if point.z < -size.z * 0.3 and strength > 7.0:
		pull = clampf(pull + signf(point.x) * -0.006 * strength * 0.2, -0.03, 0.03)


## Small arms and blows leave a small mark; glass cracks, then falls out.
func _nick(point: Vector3, amount: float) -> void:
	var size := vehicle.spec.size
	if point.y > size.y * 0.62 and vehicle.visual.model.shell != null:
		_crack_glass(0.3 + amount * 0.02, vehicle.global_transform * point)
		return
	var lamp := DentMath.lamp_at(point, size)
	if lamp >= 0 and point.y < size.y * 0.62 and point.y > size.y * 0.3:
		vehicle.lamps.break_lamp(lamp)
	dents = DentMath.add_dent(dents, point, clampf(amount * 0.0016, 0.012, 0.06))
	vehicle.visual.set_dents(dents)


func _crack_glass(amount: float, at: Vector3) -> void:
	var before := glass_gone
	cracked = minf(cracked + amount, 1.0)
	if cracked >= 0.99:
		glass_gone = minf(glass_gone + amount * 0.6, 1.0)
	if glass_gone > before or amount > 0.5:
		Sound.play_at(&"glass_break", at, -4.0)
		VehicleFx.spawn(&"glass", at)
	_send_glass()


func _send_glass() -> void:
	var state := vehicle.visual.get_value(&"glass_state")
	vehicle.visual.set_value(&"glass_state", Vector4(state.x, cracked, glass_gone, 0.0))


func _loosen(part: StringName, amount: float) -> void:
	if not vehicle.visual.has_part(part):
		return
	var level: float = loose.get(part, 0.0) + amount
	loose[part] = level
	if level >= FALL_AT:
		loose.erase(part)
		var piece := vehicle.visual.remove_part(part)
		if not piece.is_empty():
			LoosePanel.throw(vehicle, piece)
	elif level >= HANG_AT:
		vehicle.visual.set_open(part, _hang_angle(part, level))


static func _hang_angle(part: StringName, level: float) -> float:
	match part:
		&"bumper_f", &"bumper_r":
			return 0.10 + level * 0.06
		&"bonnet":
			return 0.12 + level * 0.25
		&"boot":
			return 0.2 + level * 0.3
	return 0.08 + level * 0.16


func _lose_health(amount: float, info: Dictionary) -> void:
	if exploded or amount <= 0.0:
		return
	vehicle.health = VehicleDamage.health_after(vehicle.health, amount)
	vehicle.damage_changed.emit()
	if vehicle.health <= 0.0 and _burning < 0.0:
		_burning = BURN_SECONDS * randf_range(0.8, 1.2)
		Sound.play_at(&"engine_fail", vehicle.global_position)
		if info.get("kind", &"") == &"explosion":
			_burning = 0.35
		Events.danger_raised.emit(vehicle.global_position, 18.0, 0.7)


func _shake_driver(strength: float) -> void:
	var driver := vehicle.get_driver()
	if not is_instance_valid(driver):
		return
	if vehicle.driven_by_player():
		vehicle.shake_view(strength * 0.09)
		Input.start_joy_vibration(0, 0.4, clampf(strength / 12.0, 0.2, 1.0), 0.22)
	if strength > 10.0 and driver.has_method(&"apply_damage"):
		driver.call(&"apply_damage", (strength - 10.0) * 2.0, {"kind": &"crash", "source": vehicle})


# --- over time ----------------------------------------------------------------------------


func tick(delta: float) -> void:
	_quiet = maxf(_quiet - delta, 0.0)
	if _burning >= 0.0 and not exploded:
		_burning -= delta
		if _burning < 0.0:
			_explode()


## People in front of the vehicle, every physics tick while it moves.
func sweep() -> void:
	_people.tick()


## Several times per second: dirt, rain, smoke.
func weather(delta: float) -> void:
	if vehicle.mode == Vehicle.Mode.PHYSICAL:
		_people.scan()
		var speed := vehicle.linear_velocity.length()
		var ground := vehicle.chassis.ground_kind()
		if speed > 3.0 and ground in [&"dirt", &"grass", &"sand"]:
			dirt = minf(dirt + delta * speed * 0.0011, 1.0)
		elif speed > 3.0:
			dirt = minf(dirt + delta * speed * 0.000015, 1.0)
	if Weather.rain > 0.1:
		dirt = maxf(dirt - delta * 0.02 * Weather.rain, 0.0)
	refresh()
	_update_smoke()


func refresh() -> void:
	var split: float = vehicle.spec.build.get("tone_split", vehicle.spec.size.y * 0.5)
	var value := Vector4(snappedf(dirt, 0.02), snappedf(scratches, 0.02), burnt, split)
	if value != _sent_wear:
		_sent_wear = value
		vehicle.visual.set_value(&"wear", value)


func _update_smoke() -> void:
	var near := vehicle.view_distance < 90.0
	var ratio := vehicle.health / maxf(vehicle.max_health, 1.0)
	var smoking := near and (ratio < SMOKE_AT or exploded)
	var engine := vehicle.visual.model.mark("engine", Vector3(0, 0.8, -vehicle.spec.size.z * 0.35))
	if smoking and _smoke == null:
		_smoke = VehicleFx.attach(&"engine_smoke", vehicle.visual, engine + Vector3.UP * 0.15)
	if _smoke != null:
		_smoke.emitting = smoking
		_smoke.amount_ratio = clampf(1.0 - ratio / SMOKE_AT, 0.25, 1.0)
	var burning := near and _burning >= 0.0
	if burning and _fire == null:
		_fire = VehicleFx.attach(&"engine_fire", vehicle.visual, engine + Vector3.UP * 0.1)
	if _fire != null:
		_fire.emitting = burning


func _explode() -> void:
	exploded = true
	_burning = -1.0
	burnt = 1.0
	vehicle.health = 0.0
	var at := vehicle.global_position + Vector3.UP * 0.7
	VehicleFx.spawn(&"explosion", at, Vector3.UP, 1.4)
	Sound.play_at(&"explosion", at, 2.0)
	for part: StringName in [&"bonnet", &"boot", &"door_fl", &"door_fr", &"bumper_f"]:
		if randf() < 0.6:
			_loosen(part, 1.0)
	for i in 3:
		var side := Vector3(randf_range(-0.9, 0.9), 0.7, randf_range(-1.8, 1.8))
		_bruise(side, 9.0)
	cracked = 1.0
	glass_gone = 1.0
	_send_glass()
	for corner in 4:
		vehicle.lamps.break_lamp(corner)
	refresh()
	_blast(at)
	vehicle.set_headlights(false)
	Events.danger_raised.emit(at, 70.0, 1.0)
	Events.vehicle_destroyed.emit(vehicle)
	vehicle.on_destroyed()


## Everything close is hurt and pushed, the driver included.
func _blast(at: Vector3) -> void:
	vehicle.set_physical()
	vehicle.apply_central_impulse(Vector3.UP * vehicle.mass * 4.2)
	vehicle.apply_torque_impulse(
		Vector3(randf_range(-1, 1), randf_range(-0.5, 0.5), randf_range(-1, 1)) * vehicle.mass * 1.6
	)
	for node in vehicle.get_tree().get_nodes_in_group("damageable"):
		var target := node as Node3D
		if target == null or target == vehicle or not target.is_inside_tree():
			continue
		var gap := target.global_position.distance_to(at)
		if gap > BLAST_RADIUS:
			continue
		var share := 1.0 - gap / BLAST_RADIUS
		var way := (target.global_position + Vector3.UP * 0.5 - at).normalized()
		var info := {"source": vehicle, "kind": &"explosion", "direction": way, "position": at}
		target.call(&"apply_damage", 110.0 * share, info)
		var other := target as Vehicle
		if other != null:
			other.set_physical()
			other.apply_central_impulse((way + Vector3.UP * 0.5) * other.mass * 5.0 * share)


# --- repair -------------------------------------------------------------------------------


func mend(fully: bool) -> void:
	if exploded:
		return
	if vehicle.health > 0.0:
		_burning = -1.0
	pull = 0.0
	if fully:
		dents.clear()
		scratches = 0.0
		cracked = 0.0
		glass_gone = 0.0
		loose.clear()
		vehicle.visual.restore_parts()
		vehicle.lamps.mend()
	else:
		for i in dents.size():
			dents[i].w *= 0.6
		cracked *= 0.5
	vehicle.visual.set_dents(dents)
	_send_glass()
	refresh()


func wash() -> void:
	dirt = 0.0
	refresh()


## A vehicle that came to rest on its roof can be turned over by hand.
func offer_help() -> void:
	if vehicle.global_basis.y.y > 0.35 or _help != null or exploded:
		return
	_help = Interactable.create("Desvirar", maxf(vehicle.spec.size.x, 1.6) + 1.2)
	vehicle.add_child(_help)
	_help.interacted.connect(_on_help)


func _on_help(_by: Node3D) -> void:
	vehicle.flip_upright()
	_help.queue_free()
	_help = null
