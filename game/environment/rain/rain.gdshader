shader_type spatial;
// Falling streaks in a box that travels with the camera. No particles: every
// drop computes its own place from its seed and the time.
render_mode world_vertex_coords, unshaded, cull_disabled, shadows_disabled, fog_disabled,
		depth_draw_never;

uniform vec3 eye = vec3(0.0);
uniform vec3 velocity = vec3(0.0, -11.0, 0.0);
uniform vec3 travelled = vec3(0.0);
uniform float amount = 0.0;
uniform float shelter = 0.0;
uniform vec3 tint = vec3(0.4);

const vec3 BOX = vec3(26.0, 14.0, 26.0);

varying float shown;

void vertex() {
	// VERTEX is the seed 0..1; UV the corner; UV2.x the order of appearance.
	vec3 seed = VERTEX - NODE_POSITION_WORLD;
	vec3 drop = mod(seed * BOX + travelled - eye, BOX) - BOX * 0.5 + eye;
	vec3 fall = normalize(velocity);
	vec3 side = normalize(cross(fall, drop - eye + vec3(0.001)));
	float gap = distance(drop.xz, eye.xz);
	shown = step(UV2.x, amount) * smoothstep(0.6, 1.6, gap) * (1.0 - smoothstep(9.0, 13.0, gap));
	shown *= mix(1.0, smoothstep(5.0, 7.5, gap), shelter);
	float width = 0.0045 + gap * 0.0007;
	VERTEX = drop + side * (UV.x - 0.5) * width * 2.0 + fall * (UV.y - 0.5) * 0.62;
}

void fragment() {
	ALBEDO = tint;
	ALPHA = shown * 0.34 * sin(UV.y * PI);
}
