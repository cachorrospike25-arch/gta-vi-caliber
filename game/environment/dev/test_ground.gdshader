shader_type spatial;
// Dev only: terrain and street surfaces for environment screenshots.
#include "res://environment/shaders/wetness.gdshaderinc"

uniform float porosity = 0.9;
uniform float roughness_dry = 0.92;
uniform float windows = 0.0;
global uniform float world_night;
varying vec3 place;
varying vec3 up;

void vertex() {
	place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	up = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	float grain = wet_noise(place.xz * 1.7) * 0.5 + wet_noise(place.xz * 9.0) * 0.5;
	ALBEDO = COLOR.rgb * mix(0.86, 1.08, grain);
	ROUGHNESS = roughness_dry;
	SPECULAR = 0.4;
	if (windows > 0.5 && abs(up.y) < 0.5) {
		vec2 wall = vec2(dot(place.xz, vec2(up.z, -up.x)), place.y);
		vec2 cell = floor(wall / vec2(2.6, 3.3));
		vec2 f = fract(wall / vec2(2.6, 3.3));
		float glass = step(0.2, f.x) * step(f.x, 0.8) * step(0.25, f.y) * step(f.y, 0.8);
		float seed = wet_hash(cell + floor(place.x / 40.0));
		ALBEDO = mix(ALBEDO, vec3(0.05, 0.07, 0.09), glass);
		ROUGHNESS = mix(ROUGHNESS, 0.08, glass);
		float on = step(0.6, seed) * world_night;
		vec3 lamp = mix(vec3(1.0, 0.72, 0.42), vec3(0.7, 0.85, 1.0), fract(seed * 7.0));
		EMISSION = glass * on * lamp * 1.4;
	}
	apply_wetness(place, up, VIEW_MATRIX, porosity, ALBEDO, ROUGHNESS, SPECULAR, NORMAL);
}
