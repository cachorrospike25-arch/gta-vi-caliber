// Natural ground. COLOR: r dry grass, g forest floor, b sand, a soil/crops.
// CUSTOM0: tile x, tile y, gravel, wet-sand band. UV unused (world metres).
#include "common.gdshaderinc"

uniform sampler2DArray ground_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray ground_nrm : filter_linear_mipmap_anisotropic, repeat_enable;

varying vec4 weight;
varying float gravel;
varying vec3 world_pos;
varying vec3 world_normal;

#ifdef FAR
uniform sampler2D tile_mask : filter_nearest, repeat_disable;
#endif

void vertex() {
	weight = COLOR;
	gravel = CUSTOM0.z;
	world_pos = VERTEX;
	world_normal = NORMAL;
	TANGENT = vec3(1.0, 0.0, 0.0);
	BINORMAL = normalize(cross(NORMAL, TANGENT));
#ifdef FAR
	ivec2 tile = ivec2(CUSTOM0.xy * 255.0 + 0.5);
	if (texelFetch(tile_mask, tile, 0).r > 0.5) {
		VERTEX = vec3(0.0, -500.0, 0.0);
	}
#endif
}

// far: 0 close by .. 1 distant; distant ground uses a much larger repeat.
void blend(inout vec3 albedo, inout vec3 nrm, inout float total, float amount, float layer, vec2 at, float far) {
	if (amount < 0.02) {
		return;
	}
	float metres = GROUND_METRES[int(layer)];
	vec3 a = texture(ground_albedo, vec3(at / metres, layer)).rgb;
	if (far > 0.01) {
		vec2 turned = vec2(at.x * 0.8 - at.y * 0.6, at.x * 0.6 + at.y * 0.8);
		vec3 b = texture(ground_albedo, vec3(turned / (metres * 7.3), layer)).rgb;
		a = mix(a, b, far * 0.75);
	}
	albedo += a * amount;
#ifndef FAR
	vec3 n = texture(ground_nrm, vec3(at / metres, layer)).xyz;
	nrm += mix(n, vec3(0.5, 0.5, 0.9), far * 0.8) * amount;
#else
	nrm += vec3(0.5, 0.5, 0.92) * amount;
#endif
	total += amount;
}

void fragment() {
	vec4 n1 = texture(noise_tex, world_pos.xz * 0.0041);
	vec4 n2 = texture(noise_tex, world_pos.xz * 0.037);
	float wobble = n2.r * 0.6 + n2.g * 0.4 - 0.5;
	float slope = 1.0 - normalize(world_normal).y;
	float rock = smoothstep(0.16, 0.34, slope + wobble * 0.14);
	float high = smoothstep(190.0, 330.0, world_pos.y + wobble * 60.0);
	rock = max(rock, high * smoothstep(0.05, 0.2, slope + wobble * 0.12));
	float sand = smoothstep(0.35, 0.65, weight.b + wobble * 0.35 * step(0.02, weight.b));
	float soil = smoothstep(0.4, 0.6, weight.a);
	float leaf = smoothstep(0.3, 0.7, weight.g + wobble * 0.7);
	float dry = smoothstep(0.25, 0.75, weight.r + (n1.r - 0.5) * 0.9 + wobble * 0.35);
	float stony = smoothstep(0.35, 0.7, gravel + wobble * 0.5);
	float far = smoothstep(14.0, 90.0, -VERTEX.z);
	float rest = 1.0;
	float w_rock = rock * rest * (1.0 - sand * 0.6);
	rest -= w_rock;
	float w_stony = stony * rest;
	rest -= w_stony;
	float w_sand = sand * rest;
	rest -= w_sand;
	float w_soil = soil * rest;
	rest -= w_soil;
	float w_leaf = leaf * rest;
	rest -= w_leaf;
	vec3 albedo = vec3(0.0);
	vec3 nrm = vec3(0.0);
	float total = 0.0;
	blend(albedo, nrm, total, rest * (1.0 - dry), 8.0, world_pos.xz, far);
	blend(albedo, nrm, total, rest * dry, 9.0, world_pos.xz, far);
	blend(albedo, nrm, total, w_leaf, 12.0, world_pos.xz, far);
	blend(albedo, nrm, total, w_soil, 13.0, world_pos.xz, far);
	blend(albedo, nrm, total, w_sand, 11.0, world_pos.xz, far);
	blend(albedo, nrm, total, w_stony, 7.0, world_pos.xz, far);
	if (w_rock > 0.02) {
		vec3 side = abs(world_normal);
		vec2 at = side.x > side.z ? world_pos.zy : world_pos.xy;
		at = mix(at, world_pos.xz, step(0.75, side.y));
		blend(albedo, nrm, total, w_rock, 10.0, at * vec2(1.0, -1.0), far);
	}
	albedo /= max(total, 0.001);
	nrm /= max(total, 0.001);
	// Broad colour drift hides the repeat of the tiles.
	vec3 drift = mix(vec3(0.82, 0.9, 0.78), vec3(1.16, 1.08, 1.0), n1.r);
	albedo *= mix(vec3(1.0), drift, 0.85 - 0.5 * sand) * (0.86 + 0.28 * n2.r);
	float beach = smoothstep(0.9, 0.0, world_pos.y) * step(0.02, weight.b);
	float wet = max(wetness * 0.8, beach);
	float under = smoothstep(0.0, -6.0, world_pos.y) * step(world_pos.y, 0.0);
	albedo = mix(albedo, albedo * vec3(0.4, 0.62, 0.6), under);
	ALBEDO = albedo * mix(1.0, 0.58, wet);
	ROUGHNESS = mix(nrm.z, 0.3, wet * 0.8);
	SPECULAR = 0.35;
	NORMAL_MAP = vec3(nrm.xy, 1.0);
	NORMAL_MAP_DEPTH = 1.1;
}
