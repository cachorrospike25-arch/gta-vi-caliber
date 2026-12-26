shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;

// Soft glow on the ground under a pickup, with a ring that breathes. Dimmed
// by distance so a street full of loot does not look like a runway.
uniform vec3 tint : source_color = vec3(1.0, 0.8, 0.36);
uniform float strength = 0.9;
varying flat float phase;

void vertex() {
	phase = fract(NODE_POSITION_WORLD.x * 0.37 + NODE_POSITION_WORLD.z * 0.73) * 6.28;
}

void fragment() {
	vec2 centred = UV * 2.0 - 1.0;
	float radius = length(centred);
	float beat = 0.5 + 0.5 * sin(TIME * 2.4 + phase);
	float glow = pow(clamp(1.0 - radius, 0.0, 1.0), 2.2) * 0.55;
	float at = mix(0.55, 0.78, beat);
	float ring = smoothstep(0.09, 0.0, abs(radius - at)) * (0.75 - 0.5 * beat);
	float far = clamp(1.0 - (-VERTEX.z - 22.0) / 20.0, 0.0, 1.0);
	ALBEDO = tint * strength;
	ALPHA = clamp((glow + ring) * far, 0.0, 1.0);
}
