shader_type spatial;
// Hair cards, braids and fuzz shells of every hairstyle and beard.
// strands: R tone, G coverage, B depth, A sideways slope.
// COLOR: R card tint, G depth in the volume, B root to tip, A kind of geometry
// (0 card, 0.5 shell, 1 braid).
render_mode cull_disabled, diffuse_burley, alpha_to_coverage;

uniform sampler2D strands : hint_default_white, repeat_enable, filter_linear_mipmap_anisotropic;
uniform float sway = 0.012;

instance uniform vec4 hair_color : source_color = vec4(0.05, 0.03, 0.02, 1.0);
instance uniform vec4 tip_color : source_color = vec4(0.09, 0.05, 0.03, 1.0);
// x grey share, y wetness, z length cut (0 = full), w sway
instance uniform vec4 hair_state = vec4(0.0, 0.0, 0.0, 1.0);

varying vec4 info;
varying vec3 strand_axis;
varying float shade;

float hash(vec3 p) {
	return fract(sin(dot(p, vec3(127.1, 311.7, 74.7))) * 43758.5453);
}

void vertex() {
	info = COLOR;
	float loose = COLOR.b * COLOR.b * step(COLOR.a, 0.25) + COLOR.b * COLOR.b * step(0.75, COLOR.a);
	float phase = TIME * 1.7 + COLOR.r * 5.0 + NODE_POSITION_WORLD.x * 3.0;
	VERTEX += vec3(sin(phase), 0.0, cos(phase * 0.8)) * loose * sway * hair_state.w;
	strand_axis = normalize((MODELVIEW_MATRIX * vec4(BINORMAL, 0.0)).xyz);
}

void fragment() {
	vec4 hair = texture(strands, UV);
	float level = textureQueryLod(strands, UV).x;
	float cover = hair.g * (1.0 + level * 0.30);
	float tone = hair.r;
	float depth = hair.b;
	bool shell = info.a > 0.25 && info.a < 0.75;
	if (shell) {
		// Tiny curls: cells of a hashed grid, thinner toward the outside.
		vec2 cell = floor(UV);
		vec2 f = fract(UV) - 0.5;
		float h = hash(vec3(cell, 3.0));
		float d = length(f + (vec2(h, fract(h * 7.0)) - 0.5) * 0.5);
		float dot_cover = smoothstep(0.62, 0.40, d + info.b * (0.25 + 0.35 * h));
		float distance_fill = clamp(fwidth(UV.x) * 1.2 - 0.2, 0.0, 1.0);
		cover = mix(dot_cover, step(info.b, 0.75), distance_fill);
		cover = max(cover, step(info.b, 0.2));
		tone = 0.35 + 0.4 * h;
		depth = 0.4 + 0.6 * info.b;
	}
	if (hair_state.z > 0.0 && info.b > 1.0 - hair_state.z) {
		cover = 0.0;
	}
	float edge = max(fwidth(cover), 0.02);
	ALPHA = clamp((cover - 0.42) / edge + 0.5, 0.0, 1.0);
	ALPHA_SCISSOR_THRESHOLD = 0.4;
	float grey = step(fract(info.r * 13.7 + tone * 2.0), hair_state.x);
	vec3 base = mix(hair_color.rgb, tip_color.rgb, info.b * info.b);
	base *= 0.72 + 0.56 * info.r;
	base = mix(base, vec3(0.42, 0.41, 0.40) * (0.7 + 0.5 * info.r), grey * 0.9);
	base *= 0.45 + tone * 1.05;
	float occlusion = mix(0.30, 1.0, depth) * mix(0.35, 1.0, info.g);
	ALBEDO = base * occlusion * mix(1.0, 0.55, hair_state.y);
	ROUGHNESS = mix(0.62, 0.32, hair_state.y);
	SPECULAR = 0.08;
	AO = occlusion;
	AO_LIGHT_AFFECT = 0.4;
	shade = occlusion;
	NORMAL_MAP = vec3(hair.a * 0.7 + 0.15, 0.5, 1.0);
	NORMAL_MAP_DEPTH = shell ? 0.0 : 0.8;
	BACKLIGHT = base * 0.25;
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
}

void light() {
	// Wrapped diffuse and two highlights stretched across the strands.
	float wrap = clamp((dot(NORMAL, LIGHT) + 0.35) / 1.35, 0.0, 1.0);
	DIFFUSE_LIGHT += LIGHT_COLOR * ATTENUATION * wrap / PI;
	vec3 half_way = normalize(LIGHT + VIEW);
	vec3 axis = normalize(strand_axis + NORMAL * 0.12);
	float along = dot(axis, half_way);
	float first = pow(max(0.0, 1.0 - along * along), mix(60.0, 240.0, hair_state.y));
	axis = normalize(strand_axis - NORMAL * 0.18);
	along = dot(axis, half_way);
	float second = pow(max(0.0, 1.0 - along * along), 18.0);
	float lit = wrap * ATTENUATION;
	SPECULAR_LIGHT += LIGHT_COLOR * lit * (first * (0.012 + ALBEDO * 0.35) + second * ALBEDO * 0.55) * shade;
}
