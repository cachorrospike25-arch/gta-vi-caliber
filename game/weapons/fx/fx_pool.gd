class_name FxPool
extends Node3D
## Recycled nodes for short combat effects: tracers, flashes, bursts, rings.
## Nothing is allocated while shooting once the pool is warm.

const TRACERS: int = 32
const BURSTS: int = 20
const FLASHES: int = 6
const RINGS: int = 4
const TRACER_SPEED: float = 260.0
const FLASH_SECONDS: float = 0.055

var _tracers: Array[Dictionary] = []
var _bursts: Array[CPUParticles3D] = []
var _flashes: Array[Dictionary] = []
var _rings: Array[Dictionary] = []
var _next: Dictionary = {}


func _ready() -> void:
	name = "CombatFxPool"
	top_level = true


# --- tracers -----------------------------------------------------------------


func tracer(from: Vector3, to: Vector3, tint: Color) -> void:
	var length := from.distance_to(to)
	if length < 1.5:
		return
	var slot := _take(_tracers, &"tracer", TRACERS, _new_tracer)
	var streak := minf(length * 0.6, 7.0)
	slot["from"] = from
	slot["ahead"] = (to - from) / length
	slot["length"] = length
	slot["streak"] = streak
	slot["travelled"] = 0.0
	slot["active"] = true
	var node: MeshInstance3D = slot["node"]
	(node.material_override as ShaderMaterial).set_shader_parameter("tint", tint)
	node.visible = true
	_place_tracer(slot)


func _new_tracer() -> Dictionary:
	var node := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3.ONE
	node.mesh = box
	node.material_override = FxMaterials.instance_of(FxMaterials.TRACER_SHADER)
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	return {"node": node, "active": false}


func _place_tracer(slot: Dictionary) -> void:
	var node: MeshInstance3D = slot["node"]
	var head := minf(slot["travelled"] + slot["streak"], slot["length"])
	var tail := minf(slot["travelled"], slot["length"])
	var size := maxf(head - tail, 0.01)
	var ahead: Vector3 = slot["ahead"]
	var middle: Vector3 = slot["from"] + ahead * (head + tail) * 0.5
	var up := Vector3.UP if absf(ahead.y) < 0.98 else Vector3.RIGHT
	var look := Basis.looking_at(ahead, up)
	node.global_transform = Transform3D(look.scaled_local(Vector3(0.022, 0.022, size)), middle)


# --- flashes -----------------------------------------------------------------


func flash(at: Vector3, ahead: Vector3, tint: Color, size: float) -> void:
	var slot := _take(_flashes, &"flash", FLASHES, _new_flash)
	slot["left"] = FLASH_SECONDS
	slot["active"] = true
	var node: MeshInstance3D = slot["node"]
	node.visible = true
	node.global_position = at + ahead * 0.08 * size
	node.scale = Vector3.ONE * size * randf_range(0.8, 1.2)
	(node.material_override as StandardMaterial3D).albedo_color = tint.lightened(0.4)
	var lamp: OmniLight3D = slot["lamp"]
	lamp.light_color = tint
	# Players who avoid flashing lights keep the small glow at the muzzle.
	lamp.visible = PlayerInput.pref(&"flash_effects", true)
	lamp.light_energy = 3.2 * size


func _new_flash() -> Dictionary:
	var node := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(0.34, 0.34)
	node.mesh = quad
	var material := (FxMaterials.dot(true) as StandardMaterial3D).duplicate()
	material.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	material.vertex_color_use_as_albedo = false
	material.emission_energy_multiplier = 3.0
	node.material_override = material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var lamp := OmniLight3D.new()
	lamp.omni_range = 6.5
	node.add_child(lamp)
	add_child(node)
	return {"node": node, "lamp": lamp, "active": false}


# --- bursts ------------------------------------------------------------------


## One puff of particles. look: amount, speed, size, life, gravity, spread,
## tint, additive.
func burst(at: Vector3, normal: Vector3, look: Dictionary) -> void:
	var index: int = _next.get(&"burst", 0)
	_next[&"burst"] = (index + 1) % BURSTS
	if index >= _bursts.size():
		_bursts.append(_new_burst())
	var node := _bursts[index]
	node.global_position = at
	node.direction = normal
	node.amount = maxi(int(look["amount"]), 1)
	node.lifetime = look["life"]
	node.initial_velocity_min = float(look["speed"]) * 0.4
	node.initial_velocity_max = look["speed"]
	node.spread = look.get("spread", 45.0)
	node.gravity = Vector3.DOWN * float(look.get("gravity", 9.0))
	node.scale_amount_min = float(look["size"]) * 0.5
	node.scale_amount_max = look["size"]
	node.color = look["tint"]
	node.material_override = FxMaterials.dot(look.get("additive", false))
	node.restart()
	node.emitting = true


func _new_burst() -> CPUParticles3D:
	var node := CPUParticles3D.new()
	node.one_shot = true
	node.emitting = false
	node.explosiveness = 0.95
	node.local_coords = false
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	node.mesh = quad
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var fade := Gradient.new()
	fade.offsets = PackedFloat32Array([0.0, 0.6, 1.0])
	fade.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0.7), Color(1, 1, 1, 0)])
	node.color_ramp = fade
	add_child(node)
	return node


# --- rings -------------------------------------------------------------------


func ring(at: Vector3, radius: float, tint: Color, seconds: float) -> void:
	var slot := _take(_rings, &"ring", RINGS, _new_ring)
	slot["left"] = seconds
	slot["seconds"] = seconds
	slot["radius"] = radius
	slot["active"] = true
	var node: MeshInstance3D = slot["node"]
	node.visible = true
	node.global_position = at
	(node.material_override as ShaderMaterial).set_shader_parameter("tint", tint)
	var lamp: OmniLight3D = slot["lamp"]
	lamp.light_color = tint
	lamp.omni_range = radius * 2.0


func _new_ring() -> Dictionary:
	var node := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 1.0
	sphere.height = 2.0
	sphere.radial_segments = 40
	sphere.rings = 20
	node.mesh = sphere
	node.material_override = FxMaterials.instance_of(FxMaterials.RING_SHADER)
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var lamp := OmniLight3D.new()
	node.add_child(lamp)
	add_child(node)
	return {"node": node, "lamp": lamp, "active": false}


# --- upkeep ------------------------------------------------------------------


func _process(delta: float) -> void:
	for slot in _tracers:
		if not slot["active"]:
			continue
		slot["travelled"] += TRACER_SPEED * delta
		if slot["travelled"] >= slot["length"]:
			slot["active"] = false
			(slot["node"] as MeshInstance3D).visible = false
		else:
			_place_tracer(slot)
	for slot in _flashes:
		if slot["active"]:
			slot["left"] -= delta
			if slot["left"] <= 0.0:
				slot["active"] = false
				(slot["node"] as Node3D).visible = false
	for slot in _rings:
		if slot["active"]:
			_grow_ring(slot, delta)


func _grow_ring(slot: Dictionary, delta: float) -> void:
	slot["left"] -= delta
	var node: MeshInstance3D = slot["node"]
	if slot["left"] <= 0.0:
		slot["active"] = false
		node.visible = false
		return
	var progress := 1.0 - float(slot["left"]) / float(slot["seconds"])
	node.scale = Vector3.ONE * float(slot["radius"]) * (1.0 - pow(1.0 - progress, 3.0))
	(node.material_override as ShaderMaterial).set_shader_parameter("progress", progress)
	(slot["lamp"] as OmniLight3D).light_energy = 6.0 * (1.0 - progress)


## Next slot of a ring buffer, created on first use.
func _take(pool: Array[Dictionary], key: StringName, limit: int, make: Callable) -> Dictionary:
	var index: int = _next.get(key, 0)
	_next[key] = (index + 1) % limit
	if index >= pool.size():
		pool.append(make.call())
	return pool[index]
