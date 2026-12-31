shader_type canvas_item;
// Harbour at dusk behind the main menu: sky, clouds, stars and water are
// computed; land and its lights come from tools/interface/gen_menu_art.py.
// Works in the artwork's own units (3200 x 1440, horizon at y = 880).

uniform sampler2D city : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D lights : source_color, filter_linear_mipmap, repeat_disable;
// Part of the artwork on screen: top left corner and size.
uniform vec2 view_from = vec2(580.0, 0.0);
uniform vec2 view_size = vec2(2560.0, 1440.0);
// 0 freezes everything (reduced motion).
uniform float motion : hint_range(0.0, 1.0) = 1.0;

const vec2 ART = vec2(3200.0, 1440.0);
const float HORIZON = 880.0;
const vec2 LANTERN = vec2(2452.0, 330.0);
const vec2 SUNSET = vec2(1500.0, 930.0);

float hash(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float noise(vec2 p) {
	vec2 cell = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(
			mix(hash(cell), hash(cell + vec2(1.0, 0.0)), f.x),
			mix(hash(cell + vec2(0.0, 1.0)), hash(cell + vec2(1.0, 1.0)), f.x), f.y);
}

float fbm(vec2 p) {
	float sum = 0.0;
	float weight = 0.5;
	for (int i = 0; i < 4; i++) {
		sum += noise(p) * weight;
		p = p * 2.03 + 17.1;
		weight *= 0.5;
	}
	return sum;
}

vec3 sky(vec2 p, float time) {
	float up = clamp((HORIZON - p.y) / HORIZON, 0.0, 1.0);
	vec3 color = mix(vec3(0.72, 0.40, 0.24), vec3(0.40, 0.29, 0.30), smoothstep(0.0, 0.16, up));
	color = mix(color, vec3(0.17, 0.21, 0.28), smoothstep(0.10, 0.45, up));
	color = mix(color, vec3(0.055, 0.085, 0.125), smoothstep(0.35, 1.0, up));
	float glow = length((p - SUNSET) * vec2(0.8, 1.9));
	color += vec3(0.85, 0.36, 0.12) * exp(-glow / 330.0) * 0.55;
	// Stars, only high up.
	vec2 grid = floor(p / 7.0);
	float star = step(0.9965, hash(grid)) * smoothstep(0.42, 0.85, up);
	star *= 0.45 + 0.55 * sin(time * 1.7 + hash(grid + 3.0) * 40.0);
	color += vec3(0.75, 0.82, 0.95) * max(star, 0.0) * smoothstep(3.2, 0.6, length(p - (grid + 0.5) * 7.0));
	// Long evening clouds, lit from below near the horizon.
	vec2 drift = vec2(p.x * 0.0011 - time * 0.004, p.y * 0.0072);
	float cloud = fbm(drift + fbm(drift * 1.7) * 0.6);
	float band = smoothstep(0.06, 0.24, up) * (1.0 - smoothstep(0.5, 0.95, up));
	float cover = smoothstep(0.47, 0.76, cloud) * band;
	vec3 cloud_color = mix(vec3(0.60, 0.32, 0.23), vec3(0.17, 0.19, 0.25), smoothstep(0.10, 0.46, up));
	color = mix(color, cloud_color, cover * 0.62);
	return color;
}

// Land over the sky, with its lights breathing a little.
vec3 scene(vec2 p, float time, float blur) {
	vec3 color = sky(p, time);
	vec2 uv = p / ART;
	if (uv.x > 0.0 && uv.x < 1.0 && uv.y > 0.0 && p.y < HORIZON + 4.0) {
		vec4 land = textureLod(city, uv, blur);
		color = mix(color, land.rgb, land.a);
		vec2 cell = floor(p / 19.0);
		float breath = 0.86 + 0.14 * sin(time * (0.6 + hash(cell)) + hash(cell + 9.0) * 6.28);
		color += textureLod(lights, uv, blur).rgb * breath * (1.0 + blur * 0.35);
	}
	return color;
}

// Two opposite beams that sweep round; seen from here they grow and shrink.
float beam(vec2 p, float time) {
	vec2 from = p - LANTERN;
	float turn = time * 0.55 + 0.9;
	float reach = abs(cos(turn));
	float light = 0.0;
	for (int i = 0; i < 2; i++) {
		float side = (i == 0 ? 1.0 : -1.0) * sign(cos(turn));
		vec2 axis = normalize(vec2(side, 0.05 * side));
		float along = dot(from, axis);
		float across = abs(dot(from, vec2(-axis.y, axis.x)));
		float width = 5.0 + along * 0.045;
		if (along > 0.0) {
			light += smoothstep(1.0, 0.0, across / width) * exp(-along / (980.0 * reach + 60.0)) * reach;
		}
	}
	float flash = exp(-length(from) / 60.0) * pow(1.0 - reach, 5.0);
	return light * 0.34 + flash * 0.9;
}

void fragment() {
	float time = TIME * motion;
	vec2 p = view_from + UV * view_size;
	vec3 color;
	if (p.y < HORIZON) {
		color = scene(p, time, 0.0);
		color += vec3(1.0, 0.90, 0.68) * beam(p, time);
	} else {
		float depth = p.y - HORIZON;
		float near = depth / (ART.y - HORIZON);
		// Waves grow toward the viewer.
		float swell = 1.0 / (0.028 + near * 0.9);
		vec2 wave = vec2(p.x * 0.012 * swell * 0.16, pow(depth, 0.62) * 1.35);
		float a = noise(wave + vec2(time * 0.32, -time * 0.55));
		float b = noise(wave * vec2(2.3, 1.9) + vec2(-time * 0.5, -time * 0.8) + 31.0);
		float ripple = (a - 0.5) * 0.65 + (b - 0.5) * 0.35;
		vec2 mirrored = vec2(p.x + ripple * (10.0 + depth * 0.36), HORIZON - depth * 1.02);
		mirrored.y += ripple * (12.0 + depth * 0.5);
		vec3 picture = scene(mirrored, time, 1.0 + near * 3.2);
		picture += vec3(1.0, 0.90, 0.68) * beam(mirrored, time) * 0.5;
		vec3 body = mix(vec3(0.085, 0.125, 0.155), vec3(0.022, 0.040, 0.055), smoothstep(0.0, 0.9, near));
		color = mix(picture, body, 0.16 + 0.52 * smoothstep(0.0, 1.0, near));
		// Wave fronts catch the sky, their backs go dark.
		float crest = smoothstep(0.62, 0.86, a) * smoothstep(0.35, 0.7, b);
		color += mix(vec3(0.42, 0.26, 0.19), vec3(0.10, 0.14, 0.17), near) * crest * 0.42;
		color *= 0.88 + 0.24 * a;
		// Pier lamp on the water.
		float lamp = exp(-abs(p.x - 2352.0 + ripple * 260.0) / 70.0) * smoothstep(0.30, 0.75, near);
		color += vec3(1.0, 0.70, 0.36) * lamp * (0.18 + 0.34 * crest);
		// A thin bright line where sea meets air.
		color += vec3(0.50, 0.27, 0.16) * exp(-depth / 5.0) * 0.35;
	}
	// Film grain hides banding in the wide gradients.
	color += (hash(UV * 913.0 + fract(time * 7.0)) - 0.5) * 0.018;
	COLOR = vec4(color, 1.0);
}
