class_name CombatFx
extends RefCounted
## One door for every combat effect. Prefers the Environment module's
## `Effects` class when the build has it and falls back to FxPool. Safe to
## call anywhere; without a scene it does nothing.

const SPARK_TINT: Color = Color(1.0, 0.78, 0.42)
const DUST_TINT: Color = Color(0.74, 0.69, 0.6, 0.6)
const WATER_TINT: Color = Color(0.86, 0.94, 0.97, 0.75)

static var _pool: FxPool = null


## Node that owns loose effects and projectiles: the running session, or the
## scene of `near` in tests.
static func world(near: Node = null) -> Node:
	if Game.player != null and Game.player.is_inside_tree():
		return Game.player.get_parent()
	if near != null and near.is_inside_tree():
		return (
			near.get_tree().current_scene if near.get_tree().current_scene else near.get_tree().root
		)
	var tree := Engine.get_main_loop() as SceneTree
	return tree.current_scene if tree.current_scene != null else tree.root


static func pool() -> FxPool:
	if not is_instance_valid(_pool) or not _pool.is_inside_tree():
		_pool = FxPool.new()
		world().add_child(_pool)
	return _pool


## Calls Effects.<method> when it exists and a session runs (it draws nothing
## outside of one). Returns false when the fallback has to do the job.
static func _effects(method: StringName, arguments: Array) -> bool:
	if Game.environment_rig == null or not OptionalApi.has_static(&"Effects", method):
		return false
	OptionalApi.find(&"Effects").callv(method, arguments)
	return true


# --- shots -------------------------------------------------------------------


static func tracer(from: Vector3, to: Vector3, tint: Color) -> void:
	pool().tracer(from, to, tint)


static func muzzle_flash(at: Vector3, ahead: Vector3, tint: Color, size: float = 1.0) -> void:
	pool().flash(at, ahead, tint, size)
	pool().burst(
		at,
		ahead,
		{
			"amount": 6,
			"speed": 5.0 * size,
			"size": 0.05,
			"life": 0.16,
			"gravity": 0.0,
			"spread": 22.0,
			"tint": tint.lightened(0.3),
			"additive": true
		}
	)


## What a hit looks like on the thing that was hit.
static func impact(target: Node, at: Vector3, normal: Vector3, ahead: Vector3) -> void:
	if target is CharacterBody3D:
		body_hit(at, normal)
		return
	var surface := surface_of(target, at)
	if _effects(&"impact", [surface, at, normal]):
		return
	if surface in [&"metal", &"glass"]:
		sparks(at, ahead.bounce(normal), 0.7)
		Sound.play_at(&"impact_metal", at)
	else:
		dust(at + normal * 0.05, 0.5, normal)
		sparks(at, normal, 0.25)
		Sound.play_at(&"impact_stone", at)


## People: a puff of dust and a wink of light from the clothing. No gore.
static func body_hit(at: Vector3, normal: Vector3) -> void:
	pool().burst(
		at,
		normal,
		{
			"amount": 9,
			"speed": 1.9,
			"size": 0.16,
			"life": 0.4,
			"gravity": 1.5,
			"spread": 55.0,
			"tint": Color(0.93, 0.89, 0.8, 0.55)
		}
	)
	pool().burst(
		at,
		normal,
		{
			"amount": 5,
			"speed": 3.2,
			"size": 0.04,
			"life": 0.2,
			"gravity": 4.0,
			"spread": 60.0,
			"tint": Color(1.0, 0.95, 0.8),
			"additive": true
		}
	)
	Sound.play_at(&"impact_body", at)


static func surface_of(target: Node, at: Vector3) -> StringName:
	if target is Vehicle:
		return &"metal"
	if target != null and target.has_meta(&"surface"):
		return target.get_meta(&"surface")
	if Sound.has_method(&"surface_at"):
		return Sound.call(&"surface_at", at, target)
	return &"concrete"


# --- bursts ------------------------------------------------------------------


static func sparks(at: Vector3, normal: Vector3, strength: float = 1.0) -> void:
	if _effects(&"spawn", [&"sparks", at, normal, strength]):
		return
	pool().burst(
		at,
		normal,
		{
			"amount": 8 + int(strength * 12.0),
			"speed": 5.0 + strength * 3.0,
			"size": 0.045,
			"life": 0.35,
			"gravity": 9.0,
			"tint": SPARK_TINT,
			"additive": true
		}
	)


static func embers(at: Vector3, tint: Color) -> void:
	pool().burst(
		at,
		Vector3.UP,
		{
			"amount": 5,
			"speed": 2.2,
			"size": 0.05,
			"life": 0.7,
			"gravity": 3.0,
			"spread": 65.0,
			"tint": tint.lightened(0.3),
			"additive": true
		}
	)


static func dust(at: Vector3, strength: float = 1.0, normal: Vector3 = Vector3.UP) -> void:
	if _effects(&"spawn", [&"dust", at, normal, strength]):
		return
	pool().burst(
		at,
		normal,
		{
			"amount": 6 + int(strength * 10.0),
			"speed": 1.4 + strength,
			"size": 0.35 + strength * 0.3,
			"life": 0.7,
			"gravity": -0.3,
			"spread": 70.0,
			"tint": DUST_TINT
		}
	)


static func splash(at: Vector3, strength: float = 1.0) -> void:
	var id := &"splash_big" if strength > 1.0 else &"splash"
	if _effects(&"spawn", [id, at, Vector3.UP, strength]):
		return
	pool().burst(
		at,
		Vector3.UP,
		{
			"amount": 8 + int(strength * 22.0),
			"speed": 2.0 + strength * 2.5,
			"size": 0.12,
			"life": 0.6,
			"gravity": 9.8,
			"spread": 38.0,
			"tint": WATER_TINT
		}
	)


static func bubbles(at: Vector3) -> void:
	pool().burst(
		at,
		Vector3.UP,
		{
			"amount": 9,
			"speed": 0.9,
			"size": 0.05,
			"life": 1.6,
			"gravity": -1.6,
			"spread": 40.0,
			"tint": Color(0.85, 0.95, 1.0, 0.6)
		}
	)


static func ring(at: Vector3, radius: float, tint: Color, seconds: float) -> void:
	pool().ring(at, radius, tint, seconds)
