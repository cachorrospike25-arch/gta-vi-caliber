shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;
// Windows and lamp lenses: tint, cracks around impacts and missing panes.
#include "vehicle_common.gdshaderinc"

varying vec3 part_normal;

void vertex() {
	look = int(UV2.x * 64.0);
	bruise = crush(VERTEX, NORMAL);
	part_position = VERTEX;
	part_normal = NORMAL;
}

void fragment() {
	float facing = clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0);
	float edge = pow(1.0 - facing, 4.0);
	vec3 color = vec3(0.006, 0.009, 0.010);
	float alpha = mix(0.30, 0.93, glass_state.x);
	if (look == PAL_LENS) {
		color = vec3(0.10);
		alpha = 0.10;
	} else if (look == PAL_LENS_RED) {
		color = vec3(0.20, 0.004, 0.004);
		alpha = 0.62;
	} else if (look == PAL_LENS_AMBER) {
		color = vec3(0.32, 0.09, 0.004);
		alpha = 0.55;
	}
	float roughness = 0.03;
	vec4 fine = noise_on(part_position, part_normal, 2.6);
	float hurt = clamp(glass_state.y * 0.75 + bruise * 1.6, 0.0, 1.0);
	if (hurt > 0.05) {
		float line = smoothstep(0.35, 0.8, fine.a) * smoothstep(0.0, 0.5, hurt + fine.r * 0.4 - 0.2);
		color = mix(color, vec3(0.65, 0.70, 0.72), line * 0.8);
		alpha = max(alpha, line * 0.8);
		roughness = mix(roughness, 0.4, line);
	}
	float gone = max(glass_state.z, smoothstep(0.55, 0.75, bruise));
	if (gone > 0.0) {
		float shard = noise_on(part_position, part_normal, 0.9).r + fine.a * 0.12;
		if (shard > 1.02 - gone * 0.82) {
			discard;
		}
	}
	float dirt = dirt_at(part_position, noise_on(part_position, part_normal, 0.55).r) * 0.75;
	color = mix(color, DUST, dirt);
	alpha = mix(alpha, 0.85, dirt * 0.7);
	roughness = mix(roughness, 0.8, dirt);
	float burnt = wear.z;
	color = mix(color, vec3(0.01), burnt);
	alpha = mix(alpha, 0.95, burnt);
	ALBEDO = color;
	ALPHA = clamp(alpha + edge * 0.6, 0.0, 1.0);
	METALLIC = 0.0;
	ROUGHNESS = mix(roughness, 0.8, burnt);
	SPECULAR = 0.65;
	AO = mix(1.0, COLOR.r, 0.5);
}
