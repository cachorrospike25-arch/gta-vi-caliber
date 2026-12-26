// Shared uniforms and helpers of the world shaders.
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform float night = 0.0;      // 0 day .. 1 night
uniform float wetness = 0.0;    // 0 dry .. 1 soaked
uniform vec4 lit_share = vec4(0.5); // lit windows: home, office, shop, hotel

const vec3 LAMP_WARM = vec3(1.0, 0.66, 0.36);

vec3 to_linear(vec3 c) {
	return c * (c * (c * 0.305306011 + 0.682171111) + 0.012522878);
}

float hash12(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

// Share of a repeating 0..1 cell covered by [lo, hi], box filtered over w.
float pulse(float x, float lo, float hi, float w) {
	w = max(w, 0.0004);
	float a = x - w * 0.5;
	float b = x + w * 0.5;
	float duty = hi - lo;
	float ia = floor(a) * duty + clamp(fract(a) - lo, 0.0, duty);
	float ib = floor(b) * duty + clamp(fract(b) - lo, 0.0, duty);
	return clamp((ib - ia) / w, 0.0, 1.0);
}

// Antialiased line of half width r around d = 0; keeps its energy far away.
float stroke(float d, float r, float w) {
	float reach = max(w, 0.0008);
	float cover = clamp((r - abs(d)) / reach + 0.5, 0.0, 1.0);
	return cover * min(1.0, 2.0 * r / reach);
}

// World metres covered by one repeat of each wall layer.
const float WALL_METRES[32] = float[](
	3.0, 4.0, 1.25, 1.6, 3.0, 4.8, 0.9, 0.8,
	2.4, 2.6, 1.6, 3.0, 1.6, 1.2, 2.0, 4.0,
	1.2, 2.5, 1.0, 1.6, 2.2, 0.5, 2.2, 2.5,
	2.0, 1.8, 2.4, 1.5, 2.2, 2.0, 1.0, 2.0);

const float GROUND_METRES[16] = float[](
	3.0, 7.0, 2.0, 1.1, 3.6, 1.5, 4.0, 1.6,
	2.6, 2.6, 7.0, 4.5, 2.8, 5.0, 6.0, 3.2);
