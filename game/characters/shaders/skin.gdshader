shader_type spatial;
// Human skin. The painted maps only hold masks; tone, make-up, hair shadow and
// age come from per-instance values, so everybody shares two materials.
render_mode sss_mode_skin, diffuse_burley;

uniform sampler2D masks : hint_default_black, repeat_disable, filter_linear_mipmap_anisotropic;
uniform sampler2D tone_map : hint_default_white, repeat_disable, filter_linear_mipmap_anisotropic;
uniform sampler2D relief : hint_default_transparent, repeat_disable, filter_linear_mipmap_anisotropic;
uniform sampler2D pores : hint_normal, repeat_enable, filter_linear_mipmap;
uniform bool is_head = true;
uniform float pore_scale = 11.0;
uniform float scatter : hint_range(0.0, 1.0) = 0.28;

instance uniform vec4 skin_tone : source_color, instance_index(0) = vec4(0.62, 0.42, 0.30, 1.0);
// x age, y blush, z freckles, w sweat or rain
instance uniform vec4 skin_state : instance_index(1) = vec4(0.1, 0.5, 0.0, 0.0);
// rgb colour, a strength
instance uniform vec4 lip_color : source_color, instance_index(2) = vec4(0.55, 0.24, 0.22, 0.45);
// rgb hair colour, a density of the hair shadow on the scalp
instance uniform vec4 hair_tint : source_color, instance_index(3) = vec4(0.03, 0.02, 0.015, 0.0);
// x brows, y beard shadow, z tuck the neck base under a collar
instance uniform vec4 face_hair : instance_index(4) = vec4(0.9, 0.0, 0.0, 0.0);
instance uniform vec4 underwear : source_color, instance_index(5) = vec4(0.12, 0.13, 0.16, 1.0);

varying float cloth;

void vertex() {
	cloth = is_head ? 0.0 : COLOR.r;
	// Under a collar the base of the neck steps back so it cannot poke out.
	VERTEX -= NORMAL * COLOR.g * 0.007 * face_hair.z;
}

void fragment() {
	vec4 tone = texture(tone_map, UV);
	vec3 base = skin_tone.rgb;
	float dark = 1.0 - smoothstep(0.02, 0.45, dot(base, vec3(0.3, 0.6, 0.1)));
	// Lighter palms and soles, darker lids: stronger on deeper skin.
	base *= exp2((0.5 - tone.g) * mix(1.1, 2.6, dark));
	float red = (tone.r - 0.35) * mix(1.5, 0.7, dark) * (0.6 + skin_state.y);
	base *= mix(vec3(1.0), vec3(1.10, 0.74, 0.68), clamp(red, -0.4, 1.0));
	float rough = 0.50;
	float occlusion = tone.a;
	vec2 slope = vec2(0.0);
	if (is_head) {
		vec4 mask = texture(masks, UV);
		base = mix(base, base * vec3(0.55, 0.38, 0.30), tone.b * skin_state.z * 0.8);
		vec3 lips = mix(base * vec3(0.86, 0.62, 0.62), lip_color.rgb, lip_color.a);
		base = mix(base, lips, mask.r * 0.9);
		rough = mix(rough, 0.36, mask.r);
		float stubble = mask.b * face_hair.y;
		base = mix(base, mix(hair_tint.rgb, base * 0.4, 0.35), clamp(stubble, 0.0, 0.92));
		float brow = clamp(mask.g * face_hair.x, 0.0, 1.0);
		base = mix(base, hair_tint.rgb, brow);
		base = mix(base, hair_tint.rgb, mask.a * hair_tint.a);
		rough = mix(rough, 0.62, max(max(brow, stubble * 0.6), mask.a * hair_tint.a));
		vec4 bumps = texture(relief, UV) * 2.0 - 1.0;
		slope = bumps.rg * mix(0.55, 0.35, mask.r) + bumps.ba * skin_state.x * 1.4;
	} else {
		base = mix(base, base * vec3(1.05, 0.93, 0.90) + vec3(0.05, 0.035, 0.03), tone.b * 0.8);
		rough = mix(rough, 0.30, tone.b);
	}
	vec2 fine = texture(pores, UV * pore_scale).rg * 2.0 - 1.0;
	float near = clamp(1.6 + VERTEX.z * 0.4, 0.0, 1.0);
	slope += fine * 0.26 * near;
	// Occluded skin glows red instead of going grey.
	base *= mix(vec3(0.62, 0.36, 0.30), vec3(1.0), smoothstep(0.0, 0.85, occlusion));
	if (cloth > 0.02) {
		float edge = smoothstep(0.45, 0.55, cloth);
		base = mix(base, underwear.rgb, edge);
		rough = mix(rough, 0.85, edge);
	}
	ALBEDO = base;
	ROUGHNESS = mix(rough, 0.18, skin_state.w * 0.75);
	SPECULAR = 0.38;
	NORMAL_MAP = vec3(slope * 0.5 + 0.5, 1.0);
	NORMAL_MAP_DEPTH = 1.0;
	AO = occlusion;
	AO_LIGHT_AFFECT = 0.35;
	SSS_STRENGTH = scatter * (1.0 - smoothstep(0.45, 0.55, cloth));
}
