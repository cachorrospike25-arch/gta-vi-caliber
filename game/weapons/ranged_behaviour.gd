class_name RangedBehaviour
extends HandBehaviour
## Launchers: trigger, bloom, recoil, clip and reload, driven by the numbers
## in EquipmentTable.

## The body stays square to the camera this long after a hip shot.
const HIP_SECONDS: float = 1.1
const DRY_SECONDS: float = 0.35

var bloom: float = 0.0
var reload_left: float = 0.0

var _cooldown: float = 0.0
var _hip_left: float = 0.0
var _raise: float = 0.0
## The trigger must be released between shots of non-automatic equipment.
var _latched: bool = false
var _random: RandomNumberGenerator = RandomNumberGenerator.new()


func take(new_item: ItemDef) -> void:
	super(new_item)
	bloom = 0.0
	_cooldown = 0.0
	_latched = true
	reload_left = 0.0


func interrupt() -> void:
	if reload_left > 0.0:
		reload_left = 0.0
		player.visual.stop()
	_hip_left = 0.0


func tick(delta: float) -> void:
	_cooldown = maxf(_cooldown - delta, 0.0)
	_hip_left = maxf(_hip_left - delta, 0.0)
	bloom = WeaponMath.bloom_recovered(bloom, delta)
	var raised := player.input.aim or _hip_left > 0.0
	_raise = move_toward(_raise, 1.0 if raised else 0.0, delta * (7.0 if raised else 4.0))
	if not player.input.fire_held:
		_latched = false
	_tick_reload(delta)
	if player.input.reload_pressed:
		start_reload()
	if _wants_shot():
		_pull_trigger()


func _wants_shot() -> bool:
	if _cooldown > 0.0 or reload_left > 0.0 or _latched:
		return false
	return player.input.fire_held


func _pull_trigger() -> void:
	_hip_left = HIP_SECONDS
	if data["class"] != &"auto":
		_latched = true
	if Inventory.clip_of(item.id) <= 0:
		_cooldown = DRY_SECONDS
		_latched = true
		Sound.play_at(&"empty", player.global_position)
		start_reload()
		return
	Inventory.set_clip(item.id, Inventory.clip_of(item.id) - 1)
	_cooldown = 1.0 / float(data["rate"])
	_shoot()
	bloom = WeaponMath.bloom_after_shot(bloom, data["bloom"], data["bloom_max"])
	var recoil: Vector2 = data["recoil"]
	var steady := 0.75 if player.is_crouching() else 1.0
	player.camera.kick(
		recoil.x * steady * _random.randf_range(0.85, 1.15),
		recoil.y * steady * _random.randf_range(-1.0, 1.0)
	)
	player.camera.shake(clampf(recoil.x * 0.035, 0.02, 0.2))
	hands.view.kick(recoil.x)
	player.visual.play(&"fire")
	Game.add_stat(&"shots_fired")


func _shoot() -> void:
	var origin := hands.shot_origin()
	var muzzle := hands.muzzle_position()
	var aim: Vector3 = hands.aimed_point(data["range"]) - origin
	var glow: Color = data["glow"]
	CombatFx.muzzle_flash(
		muzzle, aim.normalized(), glow, 1.6 if data["class"] == &"scatter" else 1.0
	)
	Sound.play_at(data["sound"], muzzle)
	CombatNoise.shot(player, player.global_position)
	match data["class"]:
		&"flare", &"net":
			# These fly from the muzzle, so they aim from there too.
			Payloads.launch(item, player, muzzle, _scattered(origin + aim - muzzle))
		&"pulse":
			var hit := _fire(origin, _scattered(aim), muzzle)
			Payloads.pulse(hit.get("position", origin + aim), player, data)
		&"scatter":
			_fire_pellets(origin, aim, muzzle)
		_:
			hands.report_hit(_fire(origin, _scattered(aim), muzzle))


func _fire_pellets(origin: Vector3, aim: Vector3, muzzle: Vector3) -> void:
	var best := {}
	for _i in int(data["pellets"]):
		var hit := _fire(origin, _scattered(aim), muzzle)
		if float(hit.get("damage", 0.0)) > float(best.get("damage", 0.0)):
			best = hit
	hands.report_hit(best)


func _fire(origin: Vector3, direction: Vector3, muzzle: Vector3) -> Dictionary:
	return Hitscan.fire(
		player,
		origin,
		direction,
		data["range"],
		data["damage"],
		{"weapon": item.id, "muzzle": muzzle}
	)


func _scattered(aim: Vector3) -> Vector3:
	return WeaponMath.in_cone(aim, spread(), _random.randf(), _random.randf())


# --- reload ------------------------------------------------------------------


func start_reload() -> void:
	var missing := int(data["clip"]) - Inventory.clip_of(item.id)
	if reload_left > 0.0 or missing <= 0:
		return
	if Inventory.reserve_of(item.id) <= 0:
		Events.notify.emit("Sem munição: %s" % ItemDb.get_item(data["ammo"]).name, &"warning")
		return
	reload_left = data["reload"]
	player.visual.play(&"reload")
	Sound.play_at(&"reload", player.global_position)


func _tick_reload(delta: float) -> void:
	if reload_left <= 0.0:
		return
	reload_left -= delta
	if reload_left > 0.0:
		return
	reload_left = 0.0
	var missing := int(data["clip"]) - Inventory.clip_of(item.id)
	var moved := mini(missing, Inventory.count(data["ammo"]))
	if moved > 0 and Inventory.remove(data["ammo"], moved):
		Inventory.set_clip(item.id, Inventory.clip_of(item.id) + moved)


func reload_ratio() -> float:
	return 1.0 - reload_left / float(data["reload"]) if reload_left > 0.0 else 1.0


# --- description -------------------------------------------------------------


func crosshair() -> StringName:
	if not (player.input.aim or _hip_left > 0.0):
		return &"dot"
	if uses_lens():
		return &"scope"
	return &"circle" if data["class"] == &"scatter" else &"cross"


func spread() -> float:
	var cones: Vector2 = data["spread"]
	var base := lerpf(cones.y, cones.x, _raise if player.input.aim else 0.0)
	var speed := Vector2(player.velocity.x, player.velocity.z).length()
	var airborne := player.state_id() == &"air"
	return WeaponMath.cone(base, bloom, speed, player.is_crouching(), airborne)


func zoom() -> float:
	return data["zoom"] if player.input.aim and hands.is_aiming() else 1.0


func uses_lens() -> bool:
	return data.get("lens", false) and hands.is_aiming() and _raise > 0.6


func wants_strafe() -> bool:
	return player.input.aim or _hip_left > 0.0


func aim_weight() -> float:
	return _raise


func is_busy() -> bool:
	return reload_left > 0.0
