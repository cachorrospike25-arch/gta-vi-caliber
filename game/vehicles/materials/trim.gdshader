shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
// Everything that is neither paint nor glass: plastics, metal, tyres, seats,
// lamps, grilles, number plates and the live instruments.
#include "vehicle_common.gdshaderinc"
#include "instruments.gdshaderinc"

uniform float lamp_energy = 5.0;

varying vec3 part_normal;
varying flat float lamp_level;
varying flat int lamp_kind;

float blink(float phase) {
	// Two quick flashes, then dark: reads as a beacon at any distance.
	float t = fract(TIME * 1.55 + phase);
	return step(t, 0.10) + step(0.17, t) * step(t, 0.27);
}

float level_of(int kind, vec3 p) {
	bool left = p.x < 0.0;
	bool ahead = p.z < 0.0;
	float gone = left ? (ahead ? broken.x : broken.z) : (ahead ? broken.y : broken.w);
	if (kind == 1 || kind == 2) {
		gone = left ? broken.x : broken.y;
	} else if (kind >= 4 && kind <= 6) {
		gone = left ? broken.z : broken.w;
	}
	float live = 1.0 - gone;
	switch (kind) {
		case 1: return lamps_a.x * live;
		case 2: return max(lamps_a.y, lamps_a.x) * 0.55 * live;
		case 3: return (left ? lamps_b.x : lamps_b.y) * live;
		case 4: return lamps_a.y * 0.42 * live;
		case 5: return max(lamps_a.z, lamps_a.y * 0.08) * live;
		case 6: return lamps_a.w * live;
		case 7: return lamps_b.z * blink(0.0);
		case 8: return lamps_b.z * blink(0.5);
		case 9: return lamps_b.z;
		case 10: return lamps_b.w;
		default: return 0.0;
	}
}

vec3 glow_color(int kind) {
	switch (kind) {
		case 1: return vec3(1.0, 0.93, 0.82);
		case 2: return vec3(0.92, 0.96, 1.0);
		case 3: return vec3(1.0, 0.34, 0.03);
		case 4: return vec3(1.0, 0.035, 0.02);
		case 5: return vec3(1.0, 0.05, 0.03);
		case 6: return vec3(1.0, 0.97, 0.92);
		case 7: return look == PAL_AMBER_BEACON ? vec3(1.0, 0.42, 0.04) : vec3(1.0, 0.04, 0.03);
		case 8: return vec3(0.05, 0.16, 1.0);
		default: return PALETTE_COLOR[look].rgb;
	}
}

void vertex() {
	look = int(UV2.x * 64.0);
	lamp_kind = int(PALETTE_COLOR[look].a + 0.5);
	lamp_level = 0.0;
	if (lamp_kind > 0) {
		lamp_level = level_of(lamp_kind, VERTEX);
		if (look == PAL_FAR_REAR) {
			lamp_level = max(lamp_level, lamps_a.z);
		}
	}
	bruise = crush(VERTEX, NORMAL);
	part_position = VERTEX;
	part_normal = NORMAL;
}

void fragment() {
	vec4 entry = PALETTE_COLOR[look];
	vec2 surface = PALETTE_SURFACE[look];
	vec3 color = entry.rgb;
	float roughness = surface.x;
	float metallic = surface.y;
	vec2 spot = decode_uv(UV);
	vec4 grain = noise_on(part_position, part_normal, 1.6);
	float shade = 1.0;
	bool ages = true;
	if (look == PAL_RIM || look == PAL_SEAT) {
		color = mix(color, second.rgb, second.a);
		if (look == PAL_SEAT) {
			roughness = 0.62 + grain.r * 0.2;
		}
	} else if (look == PAL_TYRE) {
		// Tread blocks on the running surface, plain rubber on the wall.
		float around = UV.x * 8.0 * 46.0;
		float tread = UV2.y * smoothstep(0.42, 0.5, abs(fract(around + abs(spot.y) * 3.0) - 0.5));
		shade = 1.0 - tread * 0.6;
		color *= 0.8 + grain.r * 0.5;
	} else if (look == PAL_MESH) {
		vec2 cell = spot * vec2(46.0, 46.0);
		cell.x += step(1.0, mod(cell.y, 2.0)) * 0.5;
		vec2 q = abs(fract(cell) - 0.5);
		shade = mix(0.12, 1.6, smoothstep(0.32, 0.42, max(q.x, q.y)));
	} else if (look == PAL_SLATS) {
		float q = abs(fract(spot.y * 26.0) - 0.5);
		shade = mix(0.12, 1.7, smoothstep(0.24, 0.36, q));
	} else if (look == PAL_PLATE) {
		vec4 drawn = plate_face(spot);
		color = drawn.rgb;
		roughness = 0.45;
	} else if (look == PAL_GAUGE) {
		vec3 dial = gauge_face(spot) * lamps_b.w;
		ALBEDO = vec3(0.004);
		ROUGHNESS = 0.2;
		EMISSION = dial * 1.6;
		ages = false;
	} else if (look == PAL_SCREEN) {
		float on = lamps_b.w;
		vec2 q = fract(part_position.xy * 22.0);
		EMISSION = mix(vec3(0.01, 0.05, 0.08), vec3(0.05, 0.28, 0.36), step(0.86, max(q.x, q.y))) * on;
	} else if (look == PAL_WOOD) {
		color *= 0.75 + 0.5 * texture(noise_map, vec2(part_position.x * 0.6, part_position.z * 5.0)).r;
	} else if (look == PAL_NET) {
		vec2 q = abs(fract(part_position.xz * 14.0) - 0.5);
		shade = mix(0.35, 1.2, smoothstep(0.3, 0.42, max(q.x, q.y)));
	}
	if (ages) {
		float dirt = dirt_at(part_position, noise_on(part_position, part_normal, 0.55).r);
		if (look == PAL_TYRE || look == PAL_RIM) {
			dirt = wear.x * (0.4 + 0.6 * grain.r);
		}
		color = mix(color, DUST * (0.7 + 0.6 * grain.r), dirt * 0.8);
		metallic *= 1.0 - dirt;
		roughness = mix(roughness, 0.95, dirt);
		float burnt = clamp(wear.z * 1.4 - grain.r * 0.4, 0.0, 1.0);
		color = mix(color, vec3(0.013, 0.012, 0.011), burnt);
		metallic *= 1.0 - burnt * 0.8;
		roughness = mix(roughness, 0.9, burnt);
		ALBEDO = color * shade;
		METALLIC = metallic;
		ROUGHNESS = roughness;
	}
	SPECULAR = 0.5;
	AO = COLOR.r;
	AO_LIGHT_AFFECT = 0.35;
	if (lamp_kind > 0 && lamp_kind < 10 && lamp_level > 0.0) {
		EMISSION = glow_color(lamp_kind) * lamp_level * lamp_energy;
	}
}
