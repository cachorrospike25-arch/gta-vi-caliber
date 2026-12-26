shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, shadows_disabled, diffuse_burley,
	specular_disabled;

// Camera-facing smoke puff with a noisy edge and soft intersection with the
// world, lit by sun and lamps from a rounded fake normal.
uniform vec3 tint : source_color = vec3(0.85, 0.88, 0.9);
uniform sampler2D depth_texture : hint_depth_texture, filter_nearest, repeat_disable;
uniform float softness = 0.8;
varying float seed;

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

void vertex() {
	seed = fract(INSTANCE_CUSTOM.x * 7.31 + float(INSTANCE_ID) * 0.618);
	mat4 billboard = mat4(
		normalize(INV_VIEW_MATRIX[0]), normalize(INV_VIEW_MATRIX[1]),
		normalize(INV_VIEW_MATRIX[2]), MODEL_MATRIX[3]);
	float angle = INSTANCE_CUSTOM.x;
	mat4 roll = mat4(
		vec4(cos(angle), -sin(angle), 0.0, 0.0), vec4(sin(angle), cos(angle), 0.0, 0.0),
		vec4(0.0, 0.0, 1.0, 0.0), vec4(0.0, 0.0, 0.0, 1.0));
	float size = length(MODEL_MATRIX[0].xyz);
	MODELVIEW_MATRIX = VIEW_MATRIX * billboard * roll
		* mat4(vec4(size, 0.0, 0.0, 0.0), vec4(0.0, size, 0.0, 0.0),
			vec4(0.0, 0.0, size, 0.0), vec4(0.0, 0.0, 0.0, 1.0));
}

void fragment() {
	vec2 centred = UV * 2.0 - 1.0;
	float radius = length(centred);
	float wobble = noise(UV * 3.5 + seed * 17.0) * 0.6 + noise(UV * 8.0 + seed * 5.0) * 0.4;
	float body = 1.0 - smoothstep(0.25, 0.98, radius + (wobble - 0.5) * 0.65);
	float depth = texture(depth_texture, SCREEN_UV).r;
	vec4 behind = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, depth, 1.0);
	float gap = VERTEX.z - behind.z / behind.w;
	float soft = clamp(gap / softness, 0.0, 1.0);
	float near = clamp((-VERTEX.z - 0.25) / 1.2, 0.0, 1.0);
	NORMAL = normalize(vec3(centred.x, -centred.y, 0.9));
	ALBEDO = tint * COLOR.rgb * (0.82 + 0.25 * wobble);
	ROUGHNESS = 1.0;
	BACKLIGHT = vec3(0.35);
	ALPHA = clamp(body * soft * near * COLOR.a, 0.0, 1.0);
}
