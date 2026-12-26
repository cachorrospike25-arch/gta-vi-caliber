class_name MeleeBehaviour
extends HandBehaviour
## Bare hands and port tools: combo chain, heavy hit, guard, parry, and a
## soft lock that turns and steps toward the most likely target.

const FISTS: Dictionary = {
	"class": &"melee",
	"grip": &"none",
	"damage": 10.0,
	"heavy": 20.0,
	"rate": 2.5,
	"range": 1.15,
	"arc": 80.0,
	"push": 1.5,
	"sound": &"swing",
}
## Hitting with whatever launcher is in hand.
const BUTT: Dictionary = {
	"class": &"melee",
	"grip": &"none",
	"damage": 16.0,
	"heavy": 16.0,
	"rate": 1.7,
	"range": 1.2,
	"arc": 80.0,
	"push": 3.5,
	"sound": &"swing",
}
const LOCK_RANGE: float = 3.6
const LOCK_CONE: float = 80.0
const PARRY_SECONDS: float = 0.22
const FIGHT_SECONDS: float = 3.0
## Share of the swing that passes before it connects.
const CONTACT: float = 0.38

var combo: MeleeCombo = MeleeCombo.new()
var fighting_left: float = 0.0

var _strike: StringName = &""
var _time: float = 0.0
var _length: float = 0.4
var _landed: bool = false
var _guard_time: float = -1.0
var _victim: Node3D = null


func take(new_item: ItemDef) -> void:
	super(new_item)
	if new_item == null:
		data = FISTS
	combo.reset()
	_strike = &""


func interrupt() -> void:
	combo.reset()
	_strike = &""
	_guard_time = -1.0


func tick(delta: float) -> void:
	fighting_left = maxf(fighting_left - delta, 0.0)
	_tick_guard(delta)
	var started := combo.tick(delta, player.input.fire_pressed, player.input.fire_held)
	if player.input.melee_pressed and not combo.is_busy():
		started = &"light"
	if started != &"" and not is_guarding():
		strike(started)
	advance(delta)


## Begins a swing. Also used by launchers for a quick shove.
func strike(kind: StringName) -> void:
	if kind == &"heavy" and not player.vitals.spend(PlayerTuning.HEAVY_COST):
		kind = &"light"
	_strike = kind
	_time = 0.0
	_landed = false
	_length = 1.0 / float(data["rate"]) * (1.45 if kind == &"heavy" else 1.0)
	combo.begin(kind, _length)
	fighting_left = FIGHT_SECONDS
	_victim = _pick_target()
	if _victim != null:
		_step_in(_victim)
	player.visual.play(_animation(kind))
	Sound.play_at(data["sound"], player.global_position, -3.0)


## Progress 0..1 of the current strike, -1 between strikes.
func swing() -> float:
	return -1.0 if _strike == &"" else clampf(_time / _length, 0.0, 1.0)


func advance(delta: float) -> void:
	if _strike == &"":
		return
	_time += delta
	if not _landed and _time >= _length * CONTACT:
		_landed = true
		_connect_hit()
	if _time >= _length:
		_strike = &""


func _animation(kind: StringName) -> StringName:
	if item != null:
		return &"swing"
	return &"kick" if kind == &"heavy" or combo.step == 2 else &"punch"


## Nearest living target around where the player looks or pushes the stick.
func _pick_target() -> Node3D:
	var wish := PlayerMotion.direction_from_input(player.input.move, player.camera.yaw)
	var ahead := wish if wish else PlayerMotion.forward_of(player.camera.yaw)
	var best: Node3D = null
	var best_score := INF
	for body in _bodies_near(LOCK_RANGE):
		if not body is CharacterBody3D or float(body.get("health")) <= 0.0:
			continue
		var offset := body.global_position - player.global_position
		offset.y = 0.0
		var angle := rad_to_deg(ahead.angle_to(offset))
		if angle > LOCK_CONE:
			continue
		var score := offset.length() + angle * 0.02
		if score < best_score:
			best_score = score
			best = body
	return best


func _step_in(victim: Node3D) -> void:
	var offset := victim.global_position - player.global_position
	offset.y = 0.0
	player.facing = PlayerMotion.yaw_of(offset.normalized())
	var gap := offset.length() - float(data["range"]) * 0.75
	if gap > 0.0 and player.is_on_floor():
		player.velocity += offset.normalized() * minf(gap * 5.0, 5.5)


func _bodies_near(radius: float) -> Array[Node3D]:
	var shape := SphereShape3D.new()
	shape.radius = radius
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	query.transform = Transform3D(Basis.IDENTITY, player.global_position + Vector3.UP)
	query.collision_mask = Layers.NPC | Layers.VEHICLE | Layers.PROP
	query.exclude = [player.get_rid()]
	var found: Array[Node3D] = []
	for hit in player.get_world_3d().direct_space_state.intersect_shape(query, 16):
		var body := hit["collider"] as Node3D
		if body != null and body not in found:
			found.append(body)
	return found


func _connect_hit() -> void:
	var facing := PlayerMotion.forward_of(player.facing)
	var reach: float = data["range"]
	var base: float = data["heavy"] if _strike == &"heavy" else data["damage"]
	var amount := base * combo.damage_scale(_strike)
	var finisher := combo.is_finisher(_strike)
	for body in _bodies_near(reach + 0.6):
		var offset := body.global_position - player.global_position
		var width := 0.32 if body is CharacterBody3D else 1.0
		if body is Vehicle:
			_hit_vehicle(body as Vehicle, facing, reach, amount)
		elif body is CharacterBody3D:
			if WeaponMath.in_swing(facing, offset, reach, data["arc"], width):
				_hit_person(body, facing, amount, finisher)
		elif body is RigidBody3D and offset.length() < reach + 0.5:
			var push := facing * float(data["push"]) * 2.0 + Vector3.UP
			(body as RigidBody3D).apply_central_impulse(push)
			_impact(body, body.global_position, -facing)
			_damage(body, amount, facing, finisher, body.global_position)


func _hit_person(body: Node3D, facing: Vector3, amount: float, finisher: bool) -> void:
	var at := body.global_position + Vector3.UP * 1.25 - facing * 0.25
	var alive := float(body.get("health")) > 0.0
	_damage(body, amount, facing, finisher, at)
	_impact(body, at, -facing)
	player.camera.shake(0.22 if finisher else 0.12)
	if alive:
		hands.report_hit({"collider": body, "critical": finisher, "damage": amount})
		CombatNoise.crime(player, &"assault", at, 2)
	Events.danger_raised.emit(at, 14.0, 0.5)


## Cars are found by their box, so the ray decides where the tool lands.
func _hit_vehicle(car: Vehicle, facing: Vector3, reach: float, amount: float) -> void:
	var from := player.global_position + Vector3.UP * 0.9
	var query := PhysicsRayQueryParameters3D.create(
		from, from + facing * (reach + 0.5), Layers.VEHICLE, [player.get_rid()]
	)
	var hit := player.get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty() or hit["collider"] != car:
		return
	_damage(car, amount * 0.25, facing, false, hit["position"])
	_impact(car, hit["position"], hit["normal"])
	if not car.player_owned:
		CombatNoise.crime(player, &"vandalism", hit["position"], 1)


func _damage(body: Node3D, amount: float, facing: Vector3, finisher: bool, at: Vector3) -> void:
	if not body.is_in_group("damageable"):
		return
	(
		body
		. call(
			"apply_damage",
			amount,
			{
				"source": player,
				"kind": &"melee",
				"position": at,
				"direction": facing,
				"push": facing * float(data["push"]) * (1.6 if finisher else 0.7),
				"knock": finisher,
			}
		)
	)


func _impact(body: Node3D, at: Vector3, normal: Vector3) -> void:
	if body is CharacterBody3D:
		Sound.play_at(&"punch", at)
		CombatFx.body_hit(at, normal)
	else:
		CombatFx.impact(body, at, normal, -normal)


# --- guard -------------------------------------------------------------------


func _tick_guard(delta: float) -> void:
	if not player.input.aim or _strike != &"":
		_guard_time = -1.0
		return
	if _guard_time < 0.0:
		_guard_time = 0.0
		player.visual.play(&"block", &"equip")
	_guard_time += delta


func is_guarding() -> bool:
	return _guard_time >= 0.0


## Damage that gets through a raised guard. A guard raised at the last moment
## turns the attack away and staggers the attacker.
func guard(amount: float, info: Dictionary) -> float:
	if not is_guarding():
		return amount
	var facing := PlayerMotion.forward_of(player.facing)
	var direction: Vector3 = info.get("direction", -facing)
	if not WeaponMath.is_guarded(facing, direction):
		return amount
	if info.get("kind") != &"melee":
		return amount * 0.85
	Sound.play_at(&"impact_metal" if item != null else &"punch", player.global_position)
	if _guard_time < PARRY_SECONDS:
		CombatFx.sparks(player.eye_position() + facing * 0.5, -facing, 1.0)
		Payloads.stun(info.get("source") as Node3D, 1.6)
		return 0.0
	if not player.vitals.spend(amount * 0.8):
		_guard_time = -1.0
		player.change_state(&"knock", {"velocity": direction * 3.0, "light": true})
		return amount * 0.7
	return amount * 0.2


func crosshair() -> StringName:
	return &"none"


func wants_strafe() -> bool:
	return is_guarding()


func aim_weight() -> float:
	return 0.7 if is_guarding() and item != null else 0.0


func is_busy() -> bool:
	return _strike != &""


## Swinging and guarding slow the feet.
func speed_scale() -> float:
	if _strike != &"":
		return 0.45
	return 0.75 if is_guarding() else 1.0
