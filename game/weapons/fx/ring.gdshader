shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;

// Expanding shell of pressure or charge: bright at the silhouette, broken up
// by moving noise, gone at the end of `progress`.
uniform vec3 tint : source_color = vec3(0.4, 1.0, 0.7);
uniform float progress : hint_range(0.0, 1.0) = 0.0;
uniform float energy = 3.0;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(hash(i), hash(i + vec2(1.0, 0.0)), u.x),
		mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), u.x),
		u.y);
}

void fragment() {
	float rim = pow(1.0 - abs(dot(normalize(NORMAL), normalize(VIEW))), 3.0);
	float arcs = noise(UV * vec2(38.0, 19.0) + progress * 9.0);
	arcs = smoothstep(0.62, 0.9, arcs);
	float fade = pow(1.0 - progress, 1.6);
	ALBEDO = tint * energy;
	ALPHA = clamp((rim * 0.8 + arcs * 0.35) * fade, 0.0, 1.0);
}
