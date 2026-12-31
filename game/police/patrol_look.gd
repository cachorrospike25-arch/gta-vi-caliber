class_name PatrolLook
extends Node3D
## Turns an ordinary car into one of the Guarda Civil: ivory and teal paint,
## lettering on the doors, a light bar that flashes and the siren.

const PAINT: Dictionary = {
	"color": Color(0.88, 0.87, 0.82),
	"color2": Color(0.05, 0.30, 0.32),
	"two_tone": 2,
	"finish": 0,
	"plate_style": 1,
}
const BLINK: float = 0.32

var _amber: MeshInstance3D
var _blue: MeshInstance3D
var _lamp: OmniLight3D
var _siren: AudioStreamPlayer3D
var _time: float = 0.0
var _on: bool = false


static func fit(car: Vehicle) -> PatrolLook:
	var look := PatrolLook.new()
	look.name = "PatrolLook"
	car.visual.add_child(look)
	look._build(car.spec.size)
	look.set_alarm(false)
	return look


func _build(size: Vector3) -> void:
	var roof := size.y + 0.02
	_box(Vector3(1.06, 0.05, 0.24), Vector3(0, roof, 0.12), Color(0.05, 0.05, 0.06), 0.0)
	_amber = _box(Vector3(0.46, 0.11, 0.2), Vector3(-0.27, roof + 0.07, 0.12), Color("ffae2b"), 5.0)
	_blue = _box(Vector3(0.46, 0.11, 0.2), Vector3(0.27, roof + 0.07, 0.12), Color("2f7dff"), 5.0)
	_lamp = OmniLight3D.new()
	_lamp.position = Vector3(0, roof + 0.4, 0.1)
	_lamp.omni_range = 13.0
	_lamp.light_energy = 2.4
	_lamp.shadow_enabled = false
	add_child(_lamp)
	for side: float in [-1.0, 1.0]:
		var plate := Label3D.new()
		plate.text = "GUARDA CIVIL"
		plate.font = UiFonts.heading()
		plate.font_size = 64
		plate.outline_size = 0
		plate.pixel_size = 0.0021
		plate.modulate = Color(0.04, 0.2, 0.22)
		plate.double_sided = false
		plate.shaded = true
		plate.position = Vector3(side * (size.x * 0.5 + 0.012), size.y * 0.5, 0.1)
		plate.rotation.y = side * PI * 0.5
		add_child(plate)


func _box(size: Vector3, at: Vector3, color: Color, glow: float) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	node.mesh = mesh
	node.position = at
	var paint := StandardMaterial3D.new()
	paint.albedo_color = color
	paint.roughness = 0.25
	if glow > 0.0:
		paint.emission_enabled = true
		paint.emission = color
		paint.emission_energy_multiplier = glow
	node.material_override = paint
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	return node


func set_alarm(on: bool) -> void:
	_on = on
	set_process(on)
	_lamp.visible = on
	_glow(_amber, false)
	_glow(_blue, false)
	if on and _siren == null:
		_siren = Sound.attach_loop(&"siren", self, -4.0)
	if _siren != null:
		_siren.stream_paused = not on


func _process(delta: float) -> void:
	_time += delta
	var first := fmod(_time, BLINK * 2.0) < BLINK
	_glow(_amber, first)
	_glow(_blue, not first)
	_lamp.light_color = Color("ffae2b") if first else Color("2f7dff")


func _glow(lamp: MeshInstance3D, lit: bool) -> void:
	(lamp.material_override as StandardMaterial3D).emission_energy_multiplier = 5.0 if lit else 0.15
