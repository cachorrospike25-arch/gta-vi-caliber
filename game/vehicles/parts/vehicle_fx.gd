class_name VehicleFx
extends RefCounted
## Particles, marks and shared emitters for vehicles. Uses the Environment
## module's `Effects` when the build has it and the combat effects otherwise.

const FALLBACKS: Dictionary = {
	&"sparks": &"sparks", &"sparks_big": &"sparks", &"dust": &"dust", &"dust_big": &"dust"
}


static func spawn(
	id: StringName, at: Vector3, normal: Vector3 = Vector3.UP, strength: float = 1.0
) -> void:
	var effects := OptionalApi.find(&"Effects")
	if effects != null:
		effects.call(&"spawn", id, at, normal, strength)
		return
	match FALLBACKS.get(id, &""):
		&"sparks":
			CombatFx.sparks(at, normal, strength)
		&"dust":
			CombatFx.dust(at, strength, normal)


## Particles that stay on the vehicle; null when the build has none.
static func attach(id: StringName, parent: Node3D, offset: Vector3) -> GPUParticles3D:
	var effects := OptionalApi.find(&"Effects")
	if effects != null:
		return effects.call(&"attach", id, parent, offset)
	return _smoke(id, parent, offset)


static func skid(trail: int, at: Vector3, normal: Vector3, width: float, strength: float) -> void:
	var effects := OptionalApi.find(&"Effects")
	if effects != null:
		effects.call(&"skid", trail, at, normal, width, strength)


## Plain smoke for builds without the Environment effects.
static func _smoke(id: StringName, parent: Node3D, offset: Vector3) -> GPUParticles3D:
	if id not in [&"engine_smoke", &"engine_fire", &"tyre_smoke"]:
		return null
	var node := GPUParticles3D.new()
	node.amount = 26
	node.lifetime = 2.2 if id != &"tyre_smoke" else 1.1
	node.local_coords = false
	node.position = offset
	node.visibility_aabb = AABB(Vector3(-4, -1, -4), Vector3(8, 9, 8))
	node.process_material = _process_for(id)
	node.draw_pass_1 = _puff(id)
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(node)
	return node


static func _process_for(id: StringName) -> ParticleProcessMaterial:
	var motion := ParticleProcessMaterial.new()
	motion.direction = Vector3.UP
	motion.spread = 18.0
	motion.initial_velocity_min = 0.6
	motion.initial_velocity_max = 1.6
	motion.gravity = Vector3(0.0, 0.9, 0.0)
	motion.scale_min = 0.5
	motion.scale_max = 1.1
	var fade := Gradient.new()
	var tint := Color(0.45, 0.45, 0.46, 0.35)
	if id == &"engine_fire":
		tint = Color(1.0, 0.45, 0.12, 0.8)
		motion.initial_velocity_max = 2.4
	fade.set_color(0, tint)
	fade.set_color(1, Color(tint.r * 0.3, tint.g * 0.3, tint.b * 0.3, 0.0))
	var ramp := GradientTexture1D.new()
	ramp.gradient = fade
	motion.color_ramp = ramp
	return motion


static func _puff(id: StringName) -> QuadMesh:
	var quad := QuadMesh.new()
	quad.size = Vector2(0.9, 0.9)
	var look := StandardMaterial3D.new()
	look.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	look.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	look.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	look.vertex_color_use_as_albedo = true
	if id == &"engine_fire":
		look.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	var round_shape := GradientTexture2D.new()
	round_shape.fill = GradientTexture2D.FILL_RADIAL
	round_shape.fill_from = Vector2(0.5, 0.5)
	round_shape.fill_to = Vector2(0.5, 0.0)
	var falloff := Gradient.new()
	falloff.set_color(0, Color.WHITE)
	falloff.set_color(1, Color(1, 1, 1, 0))
	round_shape.gradient = falloff
	look.albedo_texture = round_shape
	quad.material = look
	return quad
