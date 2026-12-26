shader_type spatial;
// Eyelashes: u runs along the lid (0..1 lower, 1..2 upper), v root to tip.
render_mode cull_disabled, shadows_disabled, depth_draw_opaque;

instance uniform vec4 lash_color : source_color, instance_index(8) = vec4(0.02, 0.014, 0.012, 0.8);

float hash(float n) {
	return fract(sin(n * 91.345) * 47453.545);
}

void fragment() {
	float v = 1.0 - UV.y;
	bool upper = UV.x > 1.0;
	float count = upper ? 58.0 : 40.0;
	float u = fract(UV.x) * count;
	float cell = floor(u);
	float lean = (hash(cell) - 0.5) * 0.9;
	float reach = mix(0.55, 1.0, hash(cell + 7.0)) * (upper ? 1.0 : 0.45);
	float d = abs(fract(u) - 0.5 - lean * v * 0.6);
	float width = mix(0.26, 0.04, clamp(v / reach, 0.0, 1.0));
	float strand = smoothstep(width, width * 0.4, d) * step(v, reach);
	// Solid line where the lashes meet the lid.
	strand = max(strand, smoothstep(0.16, 0.06, v));
	ALBEDO = lash_color.rgb;
	ALPHA = strand * lash_color.a;
	ALPHA_SCISSOR_THRESHOLD = 0.35;
	ROUGHNESS = 0.7;
	SPECULAR = 0.2;
}
