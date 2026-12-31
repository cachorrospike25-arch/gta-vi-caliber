class_name RainCurtain
extends MeshInstance3D
## Visible rain around the camera. Strength and slant follow Weather; drops
## stay outside while the camera is under a roof.

const SPEED: float = 11.0
const ROOF_PERIOD: float = 0.2

## No drops below the water surface.
var is_dry: bool = false

var _travelled := Vector3.ZERO
var _shelter: float = 0.0
var _roof: bool = false
var _wait: float = 0.0


func _ready() -> void:
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var material := ShaderMaterial.new()
	material.shader = load("res://environment/rain/rain.gdshader")
	material_override = material
	custom_aabb = AABB(Vector3(-15.0, -10.0, -15.0), Vector3(30.0, 20.0, 30.0))
	visible = false
	apply_quality()


func apply_quality() -> void:
	var count: int = QualityProfile.current()["rain_drops"]
	var dice := RandomNumberGenerator.new()
	dice.seed = 5
	var seeds := PackedVector3Array()
	var corners := PackedVector2Array()
	var orders := PackedVector2Array()
	var indices := PackedInt32Array()
	for i in count:
		var from := Vector3(dice.randf(), dice.randf(), dice.randf())
		for corner: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]:
			seeds.append(from)
			corners.append(corner)
			orders.append(Vector2(float(i) / count, 0.0))
		for index: int in [0, 1, 2, 0, 2, 3]:
			indices.append(i * 4 + index)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = seeds
	arrays[Mesh.ARRAY_TEX_UV] = corners
	arrays[Mesh.ARRAY_TEX_UV2] = orders
	arrays[Mesh.ARRAY_INDEX] = indices
	var drops := ArrayMesh.new()
	drops.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh = drops


## `tint` is the radiance of the drops: they glow with the sky behind them.
func advance(delta: float, eye: Vector3, tint: Vector3) -> void:
	visible = Weather.rain > 0.02 and not is_dry
	if not visible:
		return
	var fall := Vector3(Weather.wind.x * 0.55, -SPEED, Weather.wind.z * 0.55)
	_travelled += fall * delta
	position = eye
	_look_for_roof(delta, eye)
	_shelter = move_toward(_shelter, 1.0 if _roof else 0.0, delta * 4.0)
	var material: ShaderMaterial = material_override
	material.set_shader_parameter("eye", eye)
	material.set_shader_parameter("velocity", fall)
	material.set_shader_parameter("travelled", _travelled)
	material.set_shader_parameter("amount", smoothstep(0.0, 0.9, Weather.rain))
	material.set_shader_parameter("shelter", _shelter)
	material.set_shader_parameter("tint", tint)


func _look_for_roof(delta: float, eye: Vector3) -> void:
	_wait -= delta
	if _wait > 0.0 or not is_inside_tree():
		return
	_wait = ROOF_PERIOD
	var query := PhysicsRayQueryParameters3D.create(eye, eye + Vector3.UP * 30.0, Layers.WORLD)
	_roof = not get_world_3d().direct_space_state.intersect_ray(query).is_empty()
