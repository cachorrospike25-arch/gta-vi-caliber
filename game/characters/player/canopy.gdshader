shader_type spatial;
render_mode cull_disabled, diffuse_burley;

// Nylon wing of the Albatroz: broad stripes in the game's palette, light
// shining through, and a little flutter along the trailing edge.
uniform vec3 rust : source_color = vec3(0.71, 0.325, 0.165);
uniform vec3 ivory : source_color = vec3(0.953, 0.929, 0.878);
uniform vec3 teal : source_color = vec3(0.247, 0.655, 0.627);
uniform float cells = 9.0;

void vertex() {
	float loose = UV.y * UV.y;
	VERTEX.y += sin(TIME * 17.0 + UV.x * 40.0) * 0.022 * loose;
	VERTEX.z += sin(TIME * 13.0 + UV.x * 23.0) * 0.018 * loose;
}

void fragment() {
	float cell = floor(UV.x * cells);
	float from_middle = abs(cell - floor(cells * 0.5));
	vec3 cloth = mod(from_middle, 2.0) < 0.5 ? rust : ivory;
	if (from_middle > 3.5) {
		cloth = teal;
	}
	float seam = smoothstep(0.03, 0.0, abs(fract(UV.x * cells + 0.5) - 0.5));
	float hem = smoothstep(0.05, 0.03, UV.y) + smoothstep(0.95, 0.97, UV.y);
	ALBEDO = cloth * (1.0 - 0.35 * max(seam, hem));
	ROUGHNESS = 0.75;
	SPECULAR = 0.25;
	BACKLIGHT = cloth * 0.55;
	NORMAL = FRONT_FACING ? NORMAL : -NORMAL;
}
