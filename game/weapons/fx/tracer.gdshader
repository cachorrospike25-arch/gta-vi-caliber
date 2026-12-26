shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;

// A streak along the local Z axis of a unit box. Bright head, long tail.
uniform vec3 tint : source_color = vec3(0.6, 0.95, 0.9);
uniform float energy = 4.0;
uniform float fade : hint_range(0.0, 1.0) = 1.0;
varying float along;

void vertex() {
	along = VERTEX.z + 0.5;
}

void fragment() {
	float head = pow(1.0 - along, 1.8);
	ALBEDO = mix(tint, vec3(1.0), head * 0.6) * energy;
	ALPHA = clamp(head * fade, 0.0, 1.0);
}
