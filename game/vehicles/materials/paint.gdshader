shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
// Car paint: clear coat over a gloss, metallic, matte or pearl base, with a
// second colour, dirt, scratches, dents and scorching.
#include "vehicle_common.gdshaderinc"

varying vec3 part_normal;

void vertex() {
	look = int(UV2.x * 64.0);
	bruise = crush(VERTEX, NORMAL);
	part_position = VERTEX;
	part_normal = NORMAL;
}

vec3 base_color() {
	if (look == PAL_PAINT2) {
		return paint_b.rgb;
	}
	int mode = int(paint_b.a + 0.5);
	float side = abs(part_position.x);
	bool second_tone = (mode == 1 && part_position.y > wear.w)
			|| (mode == 2 && part_position.y < wear.w)
			|| (mode == 3 && side > 0.07 && side < 0.31 && abs(part_normal.x) < 0.75)
			|| (mode == 4 && part_normal.y > 0.7 && part_position.y < wear.w);
	return second_tone ? paint_b.rgb : paint_a.rgb;
}

void fragment() {
	int finish = int(paint_a.a + 0.5);
	vec3 color = base_color();
	vec4 grain = noise_on(part_position, part_normal, 1.3);
	float facing = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float metallic = 0.0;
	float roughness = 0.42;
	float coat = 1.0;
	if (finish == 1 || finish == 3) {
		// Flakes fade with distance before they can shimmer.
		float near = 1.0 - smoothstep(0.8, 5.5, -VERTEX.z);
		float flake = noise_on(part_position, part_normal, 13.0).g - 0.5;
		metallic = 0.62;
		roughness = 0.38 + flake * 0.12 * near;
		color *= 1.0 + flake * 0.30 * near;
		color *= mix(0.62, 1.18, facing);
		if (finish == 3) {
			vec3 shift = 0.5 + 0.5 * cos(6.2832 * (facing * 0.75 + vec3(0.0, 0.33, 0.67)));
			color = mix(color, color * 0.55 + shift * 0.4, pow(1.0 - facing, 1.4) * 0.75);
			metallic = 0.45;
		}
	} else if (finish == 2) {
		coat = 0.0;
		roughness = 0.58;
	}
	float patchy = noise_on(part_position, part_normal, 0.55).r;
	// Scuffs near impacts and light scratches all over an old car.
	float scuff = clamp(wear.y * 0.7 + bruise * 1.2, 0.0, 1.0);
	float scratch = smoothstep(1.0 - scuff * 0.85, 1.05 - scuff * 0.5, grain.b + patchy * 0.25) * step(0.02, scuff);
	color = mix(color, mix(vec3(0.42), color * 0.45, step(0.5, patchy)), scratch * 0.75);
	roughness = mix(roughness, 0.7, scratch);
	coat *= 1.0 - scratch;
	coat *= 1.0 - bruise * 0.4;
	float dirt = dirt_at(part_position, patchy);
	color = mix(color, DUST * (0.7 + 0.6 * grain.r), dirt * 0.88);
	metallic *= 1.0 - dirt;
	roughness = mix(roughness, 0.95, dirt);
	coat *= 1.0 - dirt * 0.96;
	float burnt = clamp(wear.z * 1.4 - patchy * 0.4, 0.0, 1.0);
	color = mix(color, vec3(0.012, 0.011, 0.010), burnt);
	metallic *= 1.0 - burnt;
	roughness = mix(roughness, 0.92, burnt);
	coat *= 1.0 - burnt;
	if (bruise > 0.05) {
		vec3 bump = vec3(grain.r - 0.5, grain.g - 0.5, 0.0) * bruise * 0.35;
		NORMAL = normalize(NORMAL + bump);
	}
	ALBEDO = color;
	METALLIC = metallic;
	ROUGHNESS = roughness;
	SPECULAR = 0.5;
	CLEARCOAT = coat;
	CLEARCOAT_ROUGHNESS = 0.04;
	AO = COLOR.r;
	AO_LIGHT_AFFECT = 0.25;
}
