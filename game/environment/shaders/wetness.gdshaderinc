// Rain on surfaces. Include it in any spatial shader and call apply_wetness()
// at the end of fragment(). Needs the global parameters created by Weather, so
// load such shaders with load() at run time, never with preload() in a script
// that an autoload mentions.
//
//   #include "res://environment/shaders/wetness.gdshaderinc"
//   ...
//   apply_wetness(world_position, world_normal, VIEW_MATRIX, 0.8,
//           ALBEDO, ROUGHNESS, SPECULAR, NORMAL);
//
// `porosity`: 0 metal, glass, paint .. 1 bare concrete, asphalt, soil.

global uniform float world_wetness;
global uniform float world_rain;

float wet_hash(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

float wet_noise(vec2 p) {
	vec2 cell = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(wet_hash(cell), wet_hash(cell + vec2(1.0, 0.0)), f.x),
			mix(wet_hash(cell + vec2(0.0, 1.0)), wet_hash(cell + vec2(1.0, 1.0)), f.x), f.y);
}

// 0..1 depth of standing water on flat ground.
float puddle_amount(vec2 place) {
	float shape = wet_noise(place * 0.21) * 0.6 + wet_noise(place * 0.63 + 7.0) * 0.3;
	shape += wet_noise(place * 2.3 + 3.0) * 0.1;
	float level = mix(1.05, 0.40, smoothstep(0.35, 1.0, world_wetness));
	return smoothstep(level, level + 0.09, shape);
}

// Expanding rings of falling drops: xz slope of the water surface.
vec2 rain_ripples(vec2 place, float time) {
	vec2 slope = vec2(0.0);
	for (int layer = 0; layer < 2; layer++) {
		vec2 p = place * (3.1 + float(layer) * 1.7) + float(layer) * 17.3;
		vec2 cell = floor(p);
		float seed = wet_hash(cell);
		float age = fract(time * (0.9 + seed * 0.5) + seed * 11.0);
		vec2 center = vec2(wet_hash(cell + 3.1), wet_hash(cell + 8.7)) * 0.5 + 0.25;
		vec2 away = fract(p) - center;
		float gap = length(away);
		float ring = sin((gap - age * 0.42) * 46.0) * exp(-abs(gap - age * 0.42) * 15.0);
		slope += away / max(gap, 0.02) * ring * (1.0 - age);
	}
	return slope;
}

void apply_wetness(vec3 place, vec3 up, mat4 view, float porosity, inout vec3 albedo,
		inout float roughness, inout float specular, inout vec3 normal) {
	if (world_wetness <= 0.002) {
		return;
	}
	float level = smoothstep(0.55, 0.95, up.y);
	float film = world_wetness * mix(0.55, 1.0, level);
	float pool = puddle_amount(place.xz) * smoothstep(0.96, 0.995, up.y);
	albedo *= mix(1.0, mix(0.82, 0.48, porosity), film);
	roughness = mix(roughness, mix(0.12, 0.34, porosity), film * 0.85);
	roughness = mix(roughness, 0.03, pool);
	specular = mix(specular, 0.5, film);
	if (pool > 0.0) {
		albedo *= mix(1.0, 0.7, pool);
		vec2 slope = rain_ripples(place.xz, TIME) * world_rain * 0.22;
		vec3 flat_normal = normalize((view * vec4(-slope.x, 1.0, -slope.y, 0.0)).xyz);
		normal = normalize(mix(normal, flat_normal, pool));
	}
}
