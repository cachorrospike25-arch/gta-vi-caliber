shader_type spatial;
// Sea and lake. Waves are the trains of WaterSurface; ripples come from a
// scrolling normal map; colour and foam depend on the water depth on screen.
render_mode world_vertex_coords, cull_disabled, depth_draw_opaque, shadows_disabled,
		specular_schlick_ggx;

const int TRAINS = 6;

uniform vec4 trains[TRAINS];
uniform float time = 0.0;
uniform float strength = 1.0;
uniform vec3 eye = vec3(0.0);
uniform float level = 0.0;
uniform vec3 shallow_color : source_color = vec3(0.10, 0.47, 0.46);
uniform vec3 deep_color : source_color = vec3(0.03, 0.17, 0.24);
uniform sampler2D ripples : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D foam_noise : filter_linear_mipmap, repeat_enable;
uniform sampler2D depth_map : hint_depth_texture, filter_nearest, repeat_disable;

varying vec3 place;
varying float crest;

void vertex() {
	float gap = distance(VERTEX.xz, eye.xz);
	float fade = 1.0 - smoothstep(180.0, 900.0, gap);
	float height = 0.0;
	for (int i = 0; i < TRAINS; i++) {
		height += sin(dot(trains[i].xy, VERTEX.xz) - trains[i].z * time) * trains[i].w;
	}
	crest = height * strength;
	VERTEX.y = level + crest * fade;
	NORMAL = vec3(0.0, 1.0, 0.0);
	TANGENT = vec3(1.0, 0.0, 0.0);
	BINORMAL = vec3(0.0, 0.0, 1.0);
	place = VERTEX;
}

void fragment() {
	float gap = distance(place, eye);
	vec2 slope = vec2(0.0);
	for (int i = 0; i < TRAINS; i++) {
		// Short waves would flicker far away.
		float near = 1.0 - smoothstep(60.0, 160.0, gap * length(trains[i].xy));
		slope += trains[i].xy * trains[i].w * near
				* cos(dot(trains[i].xy, place.xz) - trains[i].z * time);
	}
	slope *= strength;
	vec2 drift = vec2(-0.021, -0.013) * time;
	vec2 fine = texture(ripples, place.xz * 0.13 + drift).xy - 0.5;
	fine += texture(ripples, place.xz * 0.047 - drift.yx * 0.6).xy - 0.5;
	fine += (texture(ripples, place.xz * 0.009 + drift * 0.15).xy - 0.5) * 0.8;
	float calm = 1.0 / (1.0 + gap * 0.004);
	slope += fine * (0.22 + 0.2 * strength) * calm;
	vec3 up = normalize(vec3(-slope.x, 1.0, -slope.y));
	vec3 normal = normalize((VIEW_MATRIX * vec4(up, 0.0)).xyz);

	float raw = texture(depth_map, SCREEN_UV).r;
	vec4 behind = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, raw, 1.0);
	behind.xyz /= behind.w;
	float path = max(length(behind.xyz) - length(VERTEX), 0.0);
	vec3 bottom = (INV_VIEW_MATRIX * vec4(behind.xyz, 1.0)).xyz;
	float depth = max(place.y - bottom.y, 0.0);

	float deep = 1.0 - exp(-depth * 0.16);
	vec3 color = mix(shallow_color, deep_color, deep);
	float body = 1.0 - exp(-path * 0.32);
	float fresnel = pow(1.0 - clamp(dot(normal, VIEW), 0.0, 1.0), 5.0);
	float alpha = mix(body, 1.0, 0.04 + 0.96 * fresnel);

	float lace = texture(foam_noise, place.xz * 0.16 + drift * 1.4).r;
	lace = lace * 0.6 + texture(foam_noise, place.xz * 0.41 - drift).r * 0.4;
	float swash = 0.5 + 0.5 * sin(depth * 9.0 - time * 1.3);
	float edge = 1.0 - smoothstep(0.0, 0.55, depth);
	float foam = smoothstep(0.62, 0.36, lace + 0.55 - edge * (0.55 + 0.25 * swash));
	foam *= step(0.001, edge) * (1.0 - smoothstep(250.0, 600.0, gap));
	float cap = smoothstep(0.42, 0.75, crest) * smoothstep(0.55, 0.42, lace);
	foam = clamp(max(foam, cap * (1.0 - smoothstep(300.0, 900.0, gap))), 0.0, 1.0);
	if (!FRONT_FACING) {
		foam = 0.0;
		alpha = 0.9;
		color = shallow_color * 1.5;
	}
	ALBEDO = mix(color * 0.55, vec3(0.86, 0.9, 0.9), foam);
	// Seen from below, what lies behind is the sky: no shore to fade into.
	float shore = FRONT_FACING ? smoothstep(0.0, 0.05, depth + 0.012) : 1.0;
	ALPHA = clamp(max(alpha, foam * 0.92), 0.0, 1.0) * shore;
	ROUGHNESS = mix(mix(0.07, 0.24, smoothstep(30.0, 1500.0, gap)), 0.85, foam);
	SPECULAR = 0.4;
	METALLIC = 0.0;
	NORMAL = normal;
}
