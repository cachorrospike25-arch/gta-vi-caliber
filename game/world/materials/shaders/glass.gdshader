// Clear panes: shop fronts with real interiors, bus stops, railings.
// COLOR.rgb tint, COLOR.a base opacity.
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, specular_schlick_ggx, shadows_disabled;

#include "common.gdshaderinc"

varying vec4 tint;

void vertex() {
	tint = vec4(to_linear(COLOR.rgb), COLOR.a);
}

void fragment() {
	float facing = clamp(abs(dot(normalize(VIEW), NORMAL)), 0.0, 1.0);
	float edge = pow(1.0 - facing, 4.0);
	ALBEDO = tint.rgb * 0.4;
	ROUGHNESS = 0.05;
	SPECULAR = 0.7;
	ALPHA = clamp(tint.a + edge * 0.6, 0.0, 0.95);
}
