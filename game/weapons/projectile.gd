class_name Projectile
extends Node3D
## Anything slow enough to watch: flares, nets, cans, buoys. Moves by ray
## steps, so it never tunnels, and can bounce, burn a fuse or stop dead.

## The first thing it touched (bounce == 0) or a body it bounced off.
signal struck(hit: Dictionary)
## Fuse ran out, or it came to rest for good.
signal finished(at: Vector3)

const RADIUS: float = 0.05

var velocity: Vector3 = Vector3.ZERO
var gravity: float = WeaponMath.THROW_GRAVITY
## 0 stops at the first hit; 0.2..0.6 behaves like a can on asphalt.
var bounce: float = 0.0
## Seconds until finished; negative = no fuse.
var fuse: float = -1.0
var life: float = 8.0
var spin: Vector3 = Vector3.ZERO
var source: CollisionObject3D = null
## Turns the model along the flight path.
var points_ahead: bool = false

var _age: float = 0.0
var _resting: bool = false
var _wet: bool = false


func launch(from: Vector3, new_velocity: Vector3) -> void:
	velocity = new_velocity
	global_position = from
	_face_path()


func _physics_process(delta: float) -> void:
	_age += delta
	if (fuse >= 0.0 and _age >= fuse) or _age >= life:
		_finish()
		return
	if _resting:
		return
	velocity.y -= gravity * delta
	var from := global_position
	var to := from + velocity * delta
	var hit := _trace(from, to)
	if hit.is_empty():
		global_position = to
		_check_water()
	else:
		_collide(hit)
	rotation += spin * delta
	_face_path()


func _trace(from: Vector3, to: Vector3) -> Dictionary:
	var query := PhysicsRayQueryParameters3D.create(from, to, Layers.HITTABLE)
	if is_instance_valid(source):
		query.exclude = [source.get_rid()]
	return get_world_3d().direct_space_state.intersect_ray(query)


func _collide(hit: Dictionary) -> void:
	var normal: Vector3 = hit["normal"]
	global_position = hit["position"] + normal * RADIUS
	hit["direction"] = velocity.normalized()
	if bounce <= 0.0:
		set_physics_process(false)
		struck.emit(hit)
		return
	if velocity.length() > 2.0:
		Sound.play_at(&"clank", global_position, -10.0)
		struck.emit(hit)
	velocity = WeaponMath.bounced(velocity, normal, bounce)
	spin *= 0.6
	if velocity.length() < 0.7 and normal.y > 0.7:
		_resting = true


func _check_water() -> void:
	if _wet or WaterProbe.depth_at(global_position) < 0.0:
		return
	_wet = true
	velocity *= 0.25
	gravity *= 0.2
	CombatFx.splash(global_position, 0.6)
	Sound.play_at(&"impact_water", global_position)


func _face_path() -> void:
	if points_ahead and velocity.length_squared() > 0.5:
		var up := Vector3.UP if absf(velocity.normalized().y) < 0.98 else Vector3.RIGHT
		look_at(global_position + velocity, up)


func _finish() -> void:
	set_physics_process(false)
	finished.emit(global_position)
	queue_free()
