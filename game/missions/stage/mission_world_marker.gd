class_name MissionWorldMarker
extends Node3D
## Light column with a bright ring at its foot: "come here". One shared mesh
## and shader; only colours differ. Costs two transparent draws while near.

const VIEW_RANGE: float = 420.0
const SHADER_CODE: String = """
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform vec4 tint : source_color = vec4(1.0);
uniform float tall = 1.0;
varying float lift;

void vertex() {
	lift = UV.y;
	lift = clamp(VERTEX.y / tall + 0.5, 0.0, 1.0);
}

void fragment() {
	float fall = pow(1.0 - lift, tall > 4.0 ? 2.6 : 1.5);
	float edge = 1.0 - abs(dot(normalize(NORMAL), normalize(VIEW)));
	float wave = 0.72 + 0.28 * sin(lift * 34.0 - TIME * 3.2);
	float near = smoothstep(1.2, 4.5, length(VERTEX));
	float strength = fall * mix(0.35, 1.0, edge) * near * (tall > 4.0 ? 0.42 : wave);
	ALBEDO = tint.rgb;
	ALPHA = strength * tint.a;
}
"""

static var _shader: Shader = null
static var _column: CylinderMesh = null
static var _band: CylinderMesh = null
static var _materials: Dictionary = {}

var radius: float = 2.5


static func create(color: Color, ring_radius: float = 2.5) -> MissionWorldMarker:
	var marker := MissionWorldMarker.new()
	marker.radius = ring_radius
	_prepare()
	marker._add_part(_band, _material(color, 1.1), 0.55, ring_radius, 160.0)
	marker._add_part(_column, _material(color, 26.0), 13.0, ring_radius * 0.55, VIEW_RANGE)
	return marker


## Small ring that makes a prop readable from a few metres.
static func create_glint(color: Color = ChartStyle.SAND) -> Node3D:
	var marker := MissionWorldMarker.new()
	_prepare()
	marker._add_part(_band, _material(color, 1.1), 0.5, 0.75, 45.0)
	return marker


func _add_part(
	mesh: Mesh, material: Material, lift: float, width: float, visible_range: float
) -> void:
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.material_override = material
	part.position.y = lift
	part.scale = Vector3(width, 1.0, width)
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	part.visibility_range_end = visible_range
	part.visibility_range_end_margin = 20.0
	part.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
	add_child(part)


static func _prepare() -> void:
	if _shader != null:
		return
	_shader = Shader.new()
	_shader.code = SHADER_CODE
	_band = _tube(1.1, 40)
	_column = _tube(26.0, 28)


static func _tube(height: float, segments: int) -> CylinderMesh:
	var mesh := CylinderMesh.new()
	mesh.top_radius = 1.0
	mesh.bottom_radius = 1.0
	mesh.height = height
	mesh.radial_segments = segments
	mesh.rings = 1
	mesh.cap_top = false
	mesh.cap_bottom = false
	return mesh


static func _material(color: Color, tall: float) -> ShaderMaterial:
	var key := [color, tall]
	if not _materials.has(key):
		var material := ShaderMaterial.new()
		material.shader = _shader
		material.set_shader_parameter("tint", color)
		material.set_shader_parameter("tall", tall)
		_materials[key] = material
	return _materials[key]
