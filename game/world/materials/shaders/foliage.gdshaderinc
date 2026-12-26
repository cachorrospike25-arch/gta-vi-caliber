// Leaves, fronds, grass and crops: cards from one atlas, moved by the wind.
// COLOR rgb tint, a = ambient occlusion.
// CUSTOM0: r how far the wind sways it, g flutter, b phase, a translucency.
// Defines: BILLBOARD (whole tree on one upright card), GROUND_COVER.
#include "common.gdshaderinc"

uniform sampler2D foliage_tex : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
// Distance bands: starts to appear, fully there, starts to fade, gone.
uniform vec4 lod_range = vec4(-2.0, -1.0, 1000000.0, 1000001.0);
// Set by Weather: direction times speed in m/s.
global uniform vec3 world_wind;

varying vec3 tint;
varying float shade;
varying float glow;
varying float presence;

void vertex() {
	vec4 code = CUSTOM0;
	vec3 base = MODEL_MATRIX[3].xyz;
	// The main camera, also while the shadow maps are drawn.
	vec3 view_pos = MAIN_CAM_INV_VIEW_MATRIX[3].xyz;
	float gap = distance(base, view_pos);
	presence = smoothstep(lod_range.x, lod_range.y, gap) * (1.0 - smoothstep(lod_range.z, lod_range.w, gap));
	tint = to_linear(COLOR.rgb);
	shade = COLOR.a;
	glow = code.a;
	if (presence <= 0.0) {
		VERTEX = vec3(0.0);
	} else {
#ifdef BILLBOARD
		vec3 to_eye = normalize(vec3(view_pos.x - base.x, 0.0, view_pos.z - base.z) + vec3(0.0001, 0.0, 0.0));
		vec3 across = vec3(to_eye.z, 0.0, -to_eye.x);
		float side = VERTEX.x;
		// INSTANCE_CUSTOM: picture number, width and height of the tree.
		vec2 size = INSTANCE_CUSTOM.yz * length(MODEL_MATRIX[1].xyz);
		UV.x += INSTANCE_CUSTOM.x * 0.125;
		vec3 world = base + across * VERTEX.x * size.x + vec3(0.0, VERTEX.y * size.y, 0.0);
		VERTEX = (inverse(MODEL_MATRIX) * vec4(world, 1.0)).xyz;
		vec3 up = normalize(vec3(0.0, 0.75, 0.0) + across * side * 0.9 + to_eye * 0.55);
		NORMAL = normalize(transpose(mat3(MODEL_MATRIX)) * up);
#else
		float speed = length(world_wind);
		float strength = min(speed / 16.0, 1.0) + 0.05;
		vec3 away = speed > 0.01 ? world_wind / speed : vec3(1.0, 0.0, 0.0);
		float phase = dot(base.xz, vec2(0.071, 0.053)) + code.b * 6.28;
		float slow = sin(TIME * 1.1 + phase) * 0.5 + sin(TIME * 0.37 + phase * 1.7) * 0.5;
		float fast = sin(TIME * (4.0 + code.b * 3.0) + phase * 5.0 + VERTEX.x * 2.0);
		vec3 push = away * (0.35 + 0.65 * slow) * strength * code.r * 1.1;
		push += vec3(fast, fast * 0.6, -fast) * (0.25 + strength) * code.g * 0.09;
		mat3 turn = mat3(normalize(MODEL_MATRIX[0].xyz), normalize(MODEL_MATRIX[1].xyz), normalize(MODEL_MATRIX[2].xyz));
		VERTEX += transpose(turn) * push;
#endif
	}
}

float dither(vec2 at) {
	return fract(52.9829189 * fract(dot(at, vec2(0.06711056, 0.00583715))));
}

void fragment() {
	vec4 leaf = texture(foliage_tex, UV);
	// Far mip levels lose coverage: push alpha back up so crowns stay full.
	float mip = textureQueryLod(foliage_tex, UV).x;
	float alpha = leaf.a * (1.0 + max(mip, 0.0) * 0.28);
	if (alpha < 0.42 || presence < dither(FRAGCOORD.xy)) {
		discard;
	}
	float wet = wetness * 0.6;
	ALBEDO = leaf.rgb * tint * mix(1.0, 0.78, wet) * mix(0.42, 1.0, shade);
	ROUGHNESS = mix(0.72, 0.38, wet);
	SPECULAR = 0.25;
	AO = shade;
	AO_LIGHT_AFFECT = 0.35;
	BACKLIGHT = ALBEDO * glow * 0.75;
	if (!FRONT_FACING) {
		NORMAL = -NORMAL; // crown normals point outwards on both sides
	}
}
