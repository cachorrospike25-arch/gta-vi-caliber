// Shared by paint, trim and glass. Every visible part of a vehicle carries the
// same per-instance values, so three materials serve the whole fleet.
// Mesh data: UV2.x palette index, UV2.y free value, UV metres (see decode_uv),
// COLOR.r baked occlusion.
#include "palette.gdshaderinc"

// rgb linear, a: 0 gloss, 1 metallic, 2 matte, 3 pearl
instance uniform vec4 paint_a : instance_index(0) = vec4(0.45, 0.45, 0.45, 0.0);
// rgb linear, a: 0 none, 1 roof, 2 lower body, 3 twin stripes, 4 bonnet
instance uniform vec4 paint_b : instance_index(1) = vec4(0.02, 0.02, 0.02, 0.0);
// x dirt, y scratches, z burnt, w height where two-tone splits
instance uniform vec4 wear : instance_index(2) = vec4(0.0, 0.0, 0.0, 0.9);
// x low beam, y position lamps, z brake, w reverse
instance uniform vec4 lamps_a : instance_index(3) = vec4(0.0);
// x left indicator, y right indicator, z beacon, w cabin and screens
instance uniform vec4 lamps_b : instance_index(4) = vec4(0.0);
// Broken lamps: front left, front right, rear left, rear right
instance uniform vec4 broken : instance_index(5) = vec4(0.0);
// x window tint, y cracked, z panes gone, w free
instance uniform vec4 glass_state : instance_index(6) = vec4(0.25, 0.0, 0.0, 0.0);
// rgb linear colour of rims (wheels) or seats (interior), a: 1 when used
instance uniform vec4 second : instance_index(7) = vec4(0.0);
// Impact points in the part's own space, w: depth in metres
instance uniform vec4 dent_0 : instance_index(8) = vec4(0.0);
instance uniform vec4 dent_1 : instance_index(9) = vec4(0.0);
instance uniform vec4 dent_2 : instance_index(10) = vec4(0.0);
instance uniform vec4 dent_3 : instance_index(11) = vec4(0.0);
instance uniform vec4 dent_4 : instance_index(12) = vec4(0.0);
instance uniform vec4 dent_5 : instance_index(13) = vec4(0.0);
// xy: number plate, four characters each, z: plate style
instance uniform vec4 plate : instance_index(14) = vec4(0.0);
// x speed 0..1, y revs 0..1, z fuel 0..1, w speed in km/h
instance uniform vec4 gauges : instance_index(15) = vec4(0.0, 0.0, 1.0, 0.0);

uniform sampler2D noise_map : repeat_enable, filter_linear_mipmap_anisotropic;

varying flat int look;
varying vec3 part_position;
varying float bruise;

vec2 decode_uv(vec2 uv) {
	return (uv - 0.5) * 8.0;
}

void press(vec4 dent, vec3 grain, inout vec3 p, inout vec3 n, inout float mark) {
	if (dent.w <= 0.001) {
		return;
	}
	float reach = 0.16 + dent.w * 2.6;
	vec3 away = p - dent.xyz;
	float r = length(away) / reach;
	if (r >= 1.0) {
		return;
	}
	float fall = 1.0 - r * r;
	fall *= fall;
	float crumple = 0.55 + 0.9 * grain.x;
	p -= n * dent.w * fall * crumple;
	p += (grain - 0.5) * dent.w * fall * 0.45;
	n = normalize(n - normalize(away + 0.0001) * dent.w / reach * 3.0 * r * (1.0 - r * r) * crumple
			+ (grain - 0.5) * fall * min(dent.w * 6.0, 0.8));
	mark = max(mark, fall * clamp(dent.w * 9.0, 0.0, 1.0));
}

// Pushes the surface in around every impact point; returns how hurt it is.
float crush(inout vec3 p, inout vec3 n) {
	float mark = 0.0;
	if (dent_0.w > 0.001) {
		vec3 cell = p * 7.0;
		vec3 grain = 0.5 + 0.5 * sin(vec3(
				dot(cell, vec3(1.0, 2.3, 1.7)), dot(cell, vec3(2.1, 1.1, -1.6)), dot(cell, vec3(-1.4, 1.9, 2.2))));
		press(dent_0, grain, p, n, mark);
		press(dent_1, grain, p, n, mark);
		press(dent_2, grain, p, n, mark);
		press(dent_3, grain, p, n, mark);
		press(dent_4, grain, p, n, mark);
		press(dent_5, grain, p, n, mark);
	}
	return mark;
}

vec4 noise_on(vec3 p, vec3 n, float scale) {
	vec3 w = abs(n);
	if (w.x > w.y && w.x > w.z) {
		return texture(noise_map, p.zy * scale);
	}
	if (w.y > w.z) {
		return texture(noise_map, p.xz * scale);
	}
	return texture(noise_map, p.xy * scale);
}

// Share of dust and mud at a spot: more near the ground, patchy.
float dirt_at(vec3 p, float patchy) {
	float low = 1.0 - smoothstep(0.15, 1.35, p.y);
	return clamp(wear.x * (0.35 + 1.5 * low) + (patchy - 0.62) * 1.3 * step(0.001, wear.x), 0.0, 1.0)
			* smoothstep(0.0, 0.08, wear.x);
}

const vec3 DUST = vec3(0.17, 0.125, 0.085);
