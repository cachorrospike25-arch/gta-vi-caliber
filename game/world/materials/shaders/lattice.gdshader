// Railings, fences, trusses and nets drawn on flat quads.
// UV in metres from the lower left corner. CUSTOM0: kind, height / 50,
// pitch in cm, bar thickness in mm.
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled, diffuse_burley, specular_schlick_ggx, shadows_disabled;

#include "common.gdshaderinc"

varying vec3 paint;
varying flat ivec4 code;

void vertex() {
	code = ivec4(CUSTOM0 * 255.0 + 0.5);
	paint = to_linear(COLOR.rgb);
}

float bars(float at, float pitch, float thick, float w) {
	float cover = pulse(at / pitch + 0.5, 0.5 - thick / pitch * 0.5, 0.5 + thick / pitch * 0.5, w / pitch);
	return cover;
}

void fragment() {
	int kind = code.x;
	float height = float(code.y) / 50.0;
	float pitch = max(float(code.z), 1.0) / 100.0;
	float thick = max(float(code.w), 2.0) / 1000.0;
	vec2 p = UV;
	vec2 w = fwidth(p);
	float a = 0.0;
	if (kind == 0) {
		// Upright bars between two rails.
		a = bars(p.x, pitch, thick, w.x) * step(0.06, p.y);
		a = max(a, stroke(p.y - 0.08, 0.016, w.y));
		a = max(a, stroke(p.y - height + 0.03, 0.03, w.y));
	} else if (kind == 1) {
		// Chain link with posts every 3 m.
		float u = p.x + p.y;
		float v = p.x - p.y;
		a = max(bars(u, 0.085, 0.006, w.x + w.y), bars(v, 0.085, 0.006, w.x + w.y));
		a = max(a, bars(p.x + 1.5, 3.0, 0.06, w.x));
		a = max(a, stroke(p.y - height + 0.03, 0.025, w.y));
	} else if (kind == 2) {
		a = bars(p.y, pitch, thick, w.y);
		a = max(a, bars(p.x + 0.9, 1.8, 0.05, w.x));
	} else if (kind == 3) {
		// Truss: chords and one diagonal per bay.
		float bay = p.x / pitch;
		float k = fract(bay);
		float up = mod(floor(bay), 2.0) < 0.5 ? k : 1.0 - k;
		float d = abs(p.y - up * height) * pitch / sqrt(pitch * pitch + height * height);
		a = stroke(d, thick * 0.5, max(w.x, w.y));
		a = max(a, bars(p.x, pitch, thick, w.x));
		a = max(a, stroke(p.y - thick * 0.5, thick * 0.6, w.y));
		a = max(a, stroke(p.y - height + thick * 0.5, thick * 0.6, w.y));
	} else if (kind == 4) {
		// Wrought iron: bars with a band of rings.
		a = bars(p.x, pitch, thick, w.x) * step(p.y, height - 0.3);
		vec2 ring = vec2(mod(p.x, 0.3) - 0.15, p.y - height + 0.17);
		a = max(a, stroke(length(ring) - 0.11, 0.008, max(w.x, w.y)));
		vec2 low = vec2(mod(p.x, 0.3) - 0.15, p.y - 0.3);
		a = max(a, stroke(length(low) - 0.09, 0.007, max(w.x, w.y)) * step(p.y, 0.5));
		a = max(a, stroke(p.y - height + 0.02, 0.022, w.y));
		a = max(a, stroke(p.y - height + 0.31, 0.012, w.y));
		a = max(a, stroke(p.y - 0.06, 0.014, w.y));
	} else {
		// Net.
		a = max(bars(p.x, pitch, thick, w.x), bars(p.y, pitch, thick, w.y));
	}
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
	ALBEDO = paint;
	ROUGHNESS = mix(0.5, 0.2, wetness);
	METALLIC = 0.2;
	ALPHA = clamp(a, 0.0, 1.0);
}
