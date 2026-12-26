// Number plates and dashboard dials, drawn from the glyph map.
uniform sampler2D glyph_map : filter_linear_mipmap;

const int ISLAND[8] = {9, 12, 8, 1, 22, 5, 18, 1};

float glyph(int index, vec2 at) {
	if (index <= 0 || at.x < 0.0 || at.x > 1.0 || at.y < 0.0 || at.y > 1.0) {
		return 0.0;
	}
	vec2 cell = vec2(float(index % 8), float(index / 8));
	vec2 inside = clamp(at, 0.02, 0.98);
	return textureLod(glyph_map, (cell + vec2(inside.x, 1.0 - inside.y)) / 8.0, 0.0).r;
}

int packed_letter(float word, int place) {
	return (int(word) >> (6 * place)) & 63;
}

// spot: metres from the centre of a 0.40 x 0.13 m plate.
vec4 plate_face(vec2 spot) {
	int style = int(plate.z + 0.5);
	vec3 ground = vec3(0.78, 0.79, 0.77);
	vec3 ink = vec3(0.02, 0.03, 0.05);
	vec3 band = vec3(0.01, 0.16, 0.20);
	if (style == 1) {
		ground = vec3(0.015);
		ink = vec3(0.75);
		band = vec3(0.35, 0.05, 0.03);
	} else if (style == 2) {
		ground = vec3(0.80, 0.55, 0.05);
		band = vec3(0.02);
	} else if (style == 3) {
		ground = vec3(0.02, 0.10, 0.28);
		ink = vec3(0.85);
		band = vec3(0.75);
	}
	vec3 color = ground;
	if (spot.y > 0.034) {
		color = band;
		vec2 at = vec2((spot.x + 0.075) / 0.150 * 8.0, (spot.y - 0.0375) / 0.023);
		int place = int(floor(at.x));
		if (place >= 0 && place < 8) {
			vec2 q = vec2((fract(at.x) - 0.5) * 0.85 + 0.5, at.y);
			color = mix(color, style == 3 ? vec3(0.02, 0.1, 0.28) : vec3(0.85), glyph(ISLAND[place], q));
		}
		return vec4(color, 1.0);
	}
	float step_x = 0.0465;
	float x = (spot.x + step_x * 4.0) / step_x;
	int place = int(floor(x));
	if (place >= 0 && place < 8) {
		int letter = packed_letter(place < 4 ? plate.x : plate.y, place % 4);
		vec2 q = vec2((fract(x) - 0.5) * 0.92 + 0.5, (spot.y + 0.052) / 0.078);
		color = mix(color, ink, glyph(letter, q));
	}
	return vec4(color, 1.0);
}

float ring(vec2 p, float radius, float width) {
	return smoothstep(width, width * 0.4, abs(length(p) - radius));
}

// One dial: value 0..1 sweeps 270 degrees clockwise from lower left.
vec3 dial(vec2 p, float radius, float value, float red_from) {
	vec3 color = vec3(0.30, 0.42, 0.46) * ring(p, radius, 0.010);
	float r = length(p) / radius;
	float angle = atan(-p.x, -p.y);
	if (angle < 0.0) {
		angle += TAU;
	}
	float turn = (angle - TAU * 0.125) / (TAU * 0.75);
	if (turn >= -0.01 && turn <= 1.01) {
		float major = abs(fract(turn * 8.0 + 0.5) - 0.5) / 8.0;
		float minor = abs(fract(turn * 40.0 + 0.5) - 0.5) / 40.0;
		vec3 ink = turn > red_from ? vec3(1.0, 0.12, 0.05) : vec3(0.85, 0.92, 0.95);
		color += ink * step(major * r, 0.0055) * step(0.74, r) * step(r, 0.94);
		color += ink * 0.5 * step(minor * r, 0.0025) * step(0.84, r) * step(r, 0.94);
	}
	float at = TAU * (0.125 + 0.75 * clamp(value, 0.0, 1.05));
	vec2 needle = vec2(-sin(at), -cos(at));
	float along = dot(p, needle);
	float across = abs(p.x * needle.y - p.y * needle.x);
	float body = step(-0.12 * radius, along) * step(along, 0.86 * radius) * smoothstep(0.012, 0.006, across);
	color = mix(color, vec3(1.0, 0.22, 0.05), max(body, step(r, 0.11)));
	return color;
}

float number(vec2 p, float value, float size, int digits) {
	float drawn = 0.0;
	int whole = int(value + 0.5);
	for (int i = 0; i < digits; i++) {
		int digit = whole % 10;
		vec2 q = vec2((p.x + size * 0.62 * float(i)) / size + 0.5, p.y / size + 0.5);
		if (whole > 0 || i == 0) {
			drawn = max(drawn, glyph(27 + digit, q));
		}
		whole /= 10;
	}
	return drawn;
}

// spot: units of the panel width, centre 0.
vec3 gauge_face(vec2 spot) {
	vec3 color = dial(spot - vec2(-0.29, 0.0), 0.175, gauges.x, 2.0);
	color += dial(spot - vec2(0.29, 0.0), 0.175, gauges.y, 0.86);
	color += vec3(0.9, 0.97, 1.0) * number(spot - vec2(0.062, 0.045), gauges.w, 0.10, 3);
	// Fuel bar under the digits.
	vec2 q = spot - vec2(0.0, -0.085);
	if (abs(q.x) < 0.09 && abs(q.y) < 0.014) {
		float fill = step(q.x, -0.09 + 0.18 * gauges.z);
		vec3 tone = gauges.z < 0.15 ? vec3(1.0, 0.25, 0.05) : vec3(0.4, 0.85, 0.75);
		color += mix(vec3(0.04), tone, fill) * step(0.12, fract((q.x + 0.09) * 55.0));
	}
	return color;
}
