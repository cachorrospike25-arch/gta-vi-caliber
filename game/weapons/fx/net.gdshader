shader_type spatial;
render_mode cull_disabled, depth_draw_opaque;

// Rope mesh drawn on any closed shape: two families of diagonal strands with
// knots where they cross. Alpha scissor keeps shadows and depth cheap.
uniform vec3 rope : source_color = vec3(0.72, 0.64, 0.46);
uniform float strands = 11.0;
uniform float thickness = 0.13;

void fragment() {
	vec2 uv = UV * vec2(strands * 2.0, strands);
	float a = abs(fract(uv.x + uv.y) - 0.5) * 2.0;
	float b = abs(fract(uv.x - uv.y) - 0.5) * 2.0;
	float strand = max(smoothstep(1.0 - thickness, 1.0, a), smoothstep(1.0 - thickness, 1.0, b));
	float knot = smoothstep(1.7, 1.86, a + b);
	float mask = max(strand, knot);
	ALBEDO = rope * mix(0.75, 1.1, knot) * (0.85 + 0.15 * sin(uv.x * 40.0));
	ROUGHNESS = 0.9;
	ALPHA = mask;
	ALPHA_SCISSOR_THRESHOLD = 0.35;
}
