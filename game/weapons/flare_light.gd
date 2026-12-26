class_name FlareLight
extends Node3D
## A burning signal charge: bright ball in flight, then a fire on the ground
## or on whatever it stuck to.

const BURN_SECONDS: float = 14.0

var _light: OmniLight3D = OmniLight3D.new()
var _core: MeshInstance3D = MeshInstance3D.new()
var _age: float = 0.0
var _settled: bool = false
var _energy: float = 5.0


func _init(tint: Color) -> void:
	_light.light_color = tint
	_light.omni_range = 13.0
	_light.light_energy = _energy
	add_child(_light)
	var ball := SphereMesh.new()
	ball.radius = 0.07
	ball.height = 0.14
	ball.radial_segments = 10
	ball.rings = 6
	ball.material = FxMaterials.glow(tint.lightened(0.35), 9.0)
	_core.mesh = ball
	_core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_core)


## Stays where it hit; follows a moving body.
func settle(hit: Dictionary) -> void:
	var body := hit["collider"] as Node3D
	var home: Node = body if body is Vehicle else CombatFx.world(self)
	reparent(home, false)
	global_position = hit["position"] + hit["normal"] * 0.08
	_settled = true
	_age = 0.0
	_light.omni_range = 16.0
	_light.shadow_enabled = int(Settings.value(&"quality")) >= 2


func _process(delta: float) -> void:
	_age += delta
	var flicker := 0.82 + 0.18 * sin(_age * 31.0) * sin(_age * 17.3)
	var left := 1.0
	if _settled:
		left = clampf((BURN_SECONDS - _age) / 3.0, 0.0, 1.0)
		if _age >= BURN_SECONDS:
			queue_free()
			return
		if Engine.get_process_frames() % 9 == 0:
			CombatFx.embers(global_position, _light.light_color)
	_light.light_energy = _energy * flicker * left
	_core.scale = Vector3.ONE * (0.8 + 0.35 * flicker) * maxf(left, 0.15)
