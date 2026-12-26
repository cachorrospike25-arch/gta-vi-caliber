// Lettering from the sign atlas (R = text, G = trim). COLOR.rgb = text,
// CUSTOM0.rgb = board, CUSTOM0.a: 0 painted board, 1 back-lit, 2 neon tubes
// on a dark board, 3 loose letters without a board.
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx, cull_disabled;

#include "common.gdshaderinc"

uniform sampler2D atlas : filter_linear_mipmap_anisotropic, repeat_disable;

varying vec3 ink;
varying flat vec3 board;
varying flat int kind;

void vertex() {
	ink = to_linear(COLOR.rgb);
	board = to_linear(CUSTOM0.rgb);
	kind = int(CUSTOM0.a * 255.0 + 0.5);
}

void fragment() {
	vec2 mark = texture(atlas, UV).rg;
	float text = smoothstep(0.35, 0.65, mark.r);
	float trim = smoothstep(0.35, 0.65, mark.g);
	vec3 base = mix(board, mix(board, ink, 0.55), trim);
	base = mix(base, ink, text);
	ALBEDO = base * 0.92;
	ROUGHNESS = mix(0.42, 0.15, wetness);
	float on = night * step(0.05, lit_share.z + 0.2);
	vec3 light = vec3(0.0);
	if (kind == 0) {
		light = base * 0.16 * on;
	} else if (kind == 1) {
		light = base * mix(0.12, 1.25, on);
	} else if (kind == 2) {
		float halo = smoothstep(0.02, 0.6, mark.r);
		light = ink * (text * 3.4 + halo * 0.5) * mix(0.3, 1.0, on);
		ALBEDO = mix(board * 0.5, ink * 0.6 + 0.3, text);
	} else {
		if (mark.r < 0.5) {
			discard;
		}
		light = ink * mix(0.05, 1.6, on);
	}
	EMISSION = light;
}
