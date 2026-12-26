// Man-made ground: roads with painted markings, pavements, yards, runways.
// UV: metres across (right of a->b positive) and along the road (or plain
// metres). UV2: metres to the start and the end of the roadway.
// CUSTOM0: kind, ground layer, flags, half width * 8.
// flags: 1 crossing at start, 2 crossing at end, 4 stop line at start,
// 8 stop line at end, 16 lamps, 32 parking bays, 64 double centre line.
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx, cull_back;

#include "common.gdshaderinc"

uniform sampler2DArray ground_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray ground_nrm : filter_linear_mipmap_anisotropic, repeat_enable;

varying vec3 paint;
varying float shade;
varying flat ivec4 code;
varying vec3 world_pos;

void vertex() {
	code = ivec4(CUSTOM0 * 255.0 + 0.5);
	paint = to_linear(COLOR.rgb);
	shade = COLOR.a;
	world_pos = VERTEX;
	if (abs(NORMAL.y) > 0.6) {
		TANGENT = vec3(1.0, 0.0, 0.0);
		BINORMAL = normalize(cross(NORMAL, TANGENT));
	} else {
		TANGENT = normalize(cross(vec3(0.0, 1.0, 0.0), NORMAL));
		BINORMAL = vec3(0.0, 1.0, 0.0);
	}
}

float dashes(float along, float on, float period, float w) {
	return pulse(along / period, 0.0, on / period, w / period);
}

// Warm pools under the street lamps so far roads stay readable at night.
float lamp_pool(float x, float along, float half_width) {
	float side = half_width + 0.8;
	float a = mod(along, 64.0);
	vec2 right = vec2(x - side + 2.4, abs(a - 16.0));
	vec2 left = vec2(x + side - 2.4, abs(a - 48.0));
	float d = min(dot(right, right), dot(left, left));
	return 1.0 / (1.0 + d * 0.018) - 0.12;
}

void fragment() {
	int kind = code.x;
	int layer = code.y;
	int flags = code.z;
	float half_width = float(code.w) / 8.0;
	float x = UV.x;
	float y = UV.y;
	float wx = fwidth(x);
	float wy = fwidth(y);
	bool road = kind >= 1 && kind <= 6 || kind >= 8 && kind <= 10;

	vec2 uv = road ? world_pos.xz : vec2(x, -y);
	uv /= GROUND_METRES[layer];
	vec3 base = texture(ground_albedo, vec3(uv, float(layer))).rgb * paint;
	vec3 nrm = texture(ground_nrm, vec3(uv, float(layer))).xyz;
	float rough = nrm.z;
	vec2 bump = nrm.xy;
	vec4 n1 = texture(noise_tex, world_pos.xz * 0.013);
	vec4 n2 = texture(noise_tex, world_pos.xz * 0.11);
	base *= 0.84 + 0.3 * n1.r;

	float mark = 0.0;
	vec3 tint = vec3(0.82);
	const vec3 YELLOW = vec3(0.78, 0.47, 0.06);
	float ax = abs(x);
	if (road && kind != 6) {
		// Tyres polish the lanes, oil darkens the middle of them.
		float lane = kind == 1 ? abs(mod(ax - 0.6, 3.6) - 1.8) : abs(ax - half_width * 0.27);
		float track = smoothstep(0.35, 0.0, abs(lane - 0.75));
		base *= 1.0 - 0.13 * track * n2.r;
		rough -= 0.1 * track;
	}
	float from_start = UV2.x;
	float from_end = UV2.y;
	bool cross_a = (flags & 1) != 0;
	bool cross_b = (flags & 2) != 0;
	float clear_a = cross_a ? 9.2 : 0.0;
	float clear_b = cross_b ? 9.2 : 0.0;
	float body = step(clear_a, from_start) * step(clear_b, from_end);
	float centre = 0.0;
	if (kind == 1) {
		centre = stroke(ax - 0.86, 0.06, wx) * body;
		mark = stroke(ax - 4.2, 0.06, wx) * dashes(y, 3.0, 8.0, wy) * body;
		mark = max(mark, stroke(ax - 7.95, 0.06, wx) * body);
	} else if (kind == 2) {
		bool solid = from_start < clear_a + 16.0 && cross_a || from_end < clear_b + 16.0 && cross_b;
		centre = solid
			? stroke(ax - 0.11, 0.05, wx) * body
			: stroke(x, 0.06, wx) * dashes(y, 2.0, 6.0, wy) * body;
		if ((flags & 32) != 0) {
			float bays = step(clear_a + 3.0, from_start) * step(clear_b + 3.0, from_end);
			float edge = stroke(ax - (half_width - 2.35), 0.05, wx);
			float tick = pulse(y / 5.6, 0.0, 0.018, wy / 5.6) * step(half_width - 2.35, ax);
			mark = max(edge, tick) * bays;
		}
	} else if (kind == 3) {
		centre = stroke(ax - 0.95, 0.07, wx);
		mark = stroke(ax - 4.45, 0.07, wx) * dashes(y, 4.0, 12.0, wy);
		mark = max(mark, stroke(ax - 8.3, 0.08, wx));
		rough = mix(rough, 0.95, step(8.4, ax));
	} else if (kind == 4) {
		centre = (flags & 64) != 0
			? stroke(ax - 0.13, 0.055, wx)
			: stroke(x, 0.06, wx) * dashes(y, 4.0, 10.0, wy);
		mark = stroke(ax - (half_width - 0.35), 0.06, wx);
	} else if (kind == 5) {
		// Dirt road: worn ruts, grass creeping in between and at the edges.
		float rut = smoothstep(0.75, 0.2, abs(ax - 0.95));
		float grass = smoothstep(0.42, 0.7, n2.g + 0.25 - rut * 0.5 - 0.15 * step(ax, 0.6))
			* smoothstep(0.0, 0.5, max(0.5 - ax, ax - half_width + 0.9));
		vec3 green = texture(ground_albedo, vec3(world_pos.xz / 2.6, 8.0)).rgb;
		base = mix(base * (1.0 - 0.18 * rut), green, grass);
	} else if (kind == 8) {
		float bay = pulse(x / 2.6, 0.0, 0.04, wx / 2.6);
		mark = bay * step(0.0, y) * step(y, 4.8);
		mark = max(mark, stroke(y - 4.8, 0.05, wy));
	} else if (kind == 9) {
		// Runway: UV2 = distance to each threshold.
		float near_end = min(from_start, from_end);
		mark = stroke(ax - (half_width - 1.4), 0.45, wx);
		mark = max(mark, stroke(x, 0.45, wx) * dashes(y, 30.0, 50.0, wy) * step(60.0, near_end));
		float keys = pulse(ax / 3.6, 0.1, 0.6, wx / 3.6) * step(2.0, ax) * step(ax, half_width - 3.0);
		mark = max(mark, keys * step(8.0, near_end) * step(near_end, 38.0));
		mark = max(mark, step(5.0, ax) * step(ax, 9.0) * step(150.0, near_end) * step(near_end, 195.0));
		float rubber = smoothstep(9.0, 2.0, ax) * smoothstep(60.0, 160.0, near_end) * smoothstep(420.0, 220.0, near_end);
		base *= 1.0 - 0.45 * rubber * n2.r;
	} else if (kind == 10) {
		centre = stroke(x, 0.09, wx);
		centre = max(centre, stroke(ax - (half_width - 0.6), 0.08, wx));
	} else if (kind == 11) {
		// Sports court: UV is centred, UV2.x..y = half size.
		vec2 h = UV2;
		vec2 d = abs(vec2(x, y));
		mark = max(stroke(d.x - h.x, 0.05, wx) * step(d.y, h.y), stroke(d.y - h.y, 0.05, wy) * step(d.x, h.x));
		mark = max(mark, stroke(y, 0.05, wy) * step(d.x, h.x));
		mark = max(mark, stroke(length(vec2(x, y)) - 1.8, 0.05, wx));
		vec2 key = vec2(d.x, h.y - d.y);
		mark = max(mark, stroke(key.x - 1.8, 0.05, wx) * step(0.0, key.y) * step(key.y, 5.8));
		mark = max(mark, stroke(key.y - 5.8, 0.05, wy) * step(key.x, 1.8));
	} else if (kind == 12) {
		// Hazard stripes.
		centre = pulse((x + y) / 1.2, 0.0, 0.5, (wx + wy) / 1.2);
	}
	if (kind >= 1 && kind <= 4) {
		// Zebra crossings 4.6 to 7.9 m from the junction, stop lines behind.
		float bars = pulse(x / 1.1, 0.06, 0.56, wx / 1.1) * step(ax, half_width - 0.35);
		if (cross_a) {
			float zone = clamp((from_start - 4.6) / wy + 0.5, 0.0, 1.0) * clamp((7.9 - from_start) / wy + 0.5, 0.0, 1.0);
			mark = max(mark, bars * zone);
			if ((flags & 4) != 0) {
				mark = max(mark, stroke(from_start - 9.0, 0.2, wy) * step(x, -0.9) * step(ax, half_width - 0.3));
			}
		}
		if (cross_b) {
			float zone = clamp((from_end - 4.6) / wy + 0.5, 0.0, 1.0) * clamp((7.9 - from_end) / wy + 0.5, 0.0, 1.0);
			mark = max(mark, bars * zone);
			if ((flags & 8) != 0) {
				mark = max(mark, stroke(from_end - 9.0, 0.2, wy) * step(0.9, x) * step(ax, half_width - 0.3));
			}
		}
		// Manholes, one every 36 m, a little off the lane centre.
		if (kind <= 2) {
			float slot = floor(y / 36.0);
			vec2 at = vec2((hash12(vec2(slot, float(code.w))) - 0.5) * half_width * 1.2, slot * 36.0 + 18.0);
			float d = distance(vec2(x, y), at);
			float lid = 1.0 - smoothstep(0.34 - wx, 0.34 + wx, d);
			float ring = stroke(d - 0.35, 0.03, wx);
			float cast = 0.6 + 0.4 * step(0.5, fract(x * 9.0)) * step(0.5, fract(y * 9.0));
			base = mix(base, vec3(0.1, 0.095, 0.09) * cast, lid);
			base = mix(base, vec3(0.02), ring);
			rough = mix(rough, 0.5, lid);
		}
	}
	float wear = 0.5 + 0.42 * smoothstep(0.15, 0.6, n2.g * 0.6 + n1.g * 0.4);
	base = mix(base, tint, mark * wear);
	base = mix(base, YELLOW, centre * wear);
	bump = mix(bump, vec2(0.5), max(mark, centre) * 0.5);

	// Water: everything darkens, hollows turn into mirrors.
	float hollow = n1.g * 0.55 + n2.r * 0.45;
	float flat_ground = smoothstep(0.75, 0.95, normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz).y);
	float puddle = smoothstep(0.80 - wetness * 0.34, 0.88 - wetness * 0.34, hollow) * flat_ground;
	puddle *= smoothstep(0.25, 0.6, wetness);
	ALBEDO = base * mix(1.0, 0.55, wetness) * mix(1.0, 0.6, puddle) * mix(0.55, 1.0, shade);
	rough = mix(rough, 0.32, wetness * 0.85);
	ROUGHNESS = mix(rough, 0.02, puddle);
	SPECULAR = 0.5;
	NORMAL_MAP = vec3(mix(bump, vec2(0.5), puddle), 1.0);
	AO = shade;
	AO_LIGHT_AFFECT = 0.3;
	if ((flags & 16) != 0 && night > 0.01) {
		float gap = -VERTEX.z;
		float pool = lamp_pool(x, y, half_width) * smoothstep(12.0, 70.0, gap);
		EMISSION = (base + mark * 0.2) * LAMP_WARM * max(pool, 0.0) * night * 0.85;
	}
}
