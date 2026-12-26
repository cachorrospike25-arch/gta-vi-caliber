class_name SmokeCloud
extends Node3D
## A bank of fog that hides whoever stands in it. blocks() is part of every
## line-of-sight test in the game.

const RADIUS: float = 5.5
const GROW_SECONDS: float = 1.6
const SECONDS: float = 16.0
const FADE_SECONDS: float = 3.5

static var _active: Array[SmokeCloud] = []

var _age: float = 0.0
var _puffs: GPUParticles3D


## Does smoke hide `to` from `from`? A cloud hides things once half grown.
static func blocks(from: Vector3, to: Vector3) -> bool:
	for cloud in _active:
		if not is_instance_valid(cloud) or cloud._age < GROW_SECONDS * 0.5:
			continue
		if cloud._age > SECONDS - FADE_SECONDS * 0.5:
			continue
		var centre := cloud.global_position + Vector3.UP * 1.2
		var near := Geometry3D.get_closest_point_to_segment(centre, from, to)
		if near.distance_to(centre) < cloud.current_radius() * 0.75:
			return true
	return false


func current_radius() -> float:
	return RADIUS * clampf(_age / GROW_SECONDS, 0.0, 1.0)


func _ready() -> void:
	add_to_group("smoke_clouds")
	_active.append(self)
	_puffs = GPUParticles3D.new()
	var quality := int(Settings.value(&"quality"))
	_puffs.amount = [26, 40, 64, 90][clampi(quality, 0, 3)]
	_puffs.lifetime = 5.0
	_puffs.preprocess = 0.0
	_puffs.randomness = 0.4
	_puffs.visibility_aabb = AABB(Vector3(-9, -2, -9), Vector3(18, 10, 18))
	_puffs.process_material = _motion()
	_puffs.draw_pass_1 = _puff_mesh()
	_puffs.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_puffs)


func _motion() -> ParticleProcessMaterial:
	var motion := ParticleProcessMaterial.new()
	motion.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	motion.emission_sphere_radius = 1.4
	motion.direction = Vector3.UP
	motion.spread = 180.0
	motion.initial_velocity_min = 0.6
	motion.initial_velocity_max = 2.6
	motion.damping_min = 0.8
	motion.damping_max = 1.6
	motion.gravity = Vector3(0.0, 0.12, 0.0)
	motion.scale_min = 2.6
	motion.scale_max = 4.6
	motion.angle_min = -180.0
	motion.angle_max = 180.0
	motion.angular_velocity_min = -12.0
	motion.angular_velocity_max = 12.0
	var fade := Gradient.new()
	fade.offsets = PackedFloat32Array([0.0, 0.18, 0.7, 1.0])
	fade.colors = PackedColorArray(
		[Color(1, 1, 1, 0), Color(1, 1, 1, 0.5), Color(1, 1, 1, 0.4), Color(1, 1, 1, 0)]
	)
	var ramp := GradientTexture1D.new()
	ramp.gradient = fade
	motion.color_ramp = ramp
	return motion


func _puff_mesh() -> QuadMesh:
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	quad.material = FxMaterials.puff(Color(0.84, 0.87, 0.89))
	return quad


func _physics_process(delta: float) -> void:
	_age += delta
	if _age > SECONDS - FADE_SECONDS:
		_puffs.emitting = false
	if _age > SECONDS + 1.5:
		queue_free()


func _exit_tree() -> void:
	_active.erase(self)
