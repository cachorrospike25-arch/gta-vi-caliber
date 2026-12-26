shader_type sky;
// Sky of Ilhavera: simulated clear air, sun, moon, stars and the cloud dome.

#include "res://environment/shaders/atmosphere.gdshaderinc"

uniform sampler2D dome_a : filter_linear, repeat_disable;
uniform sampler2D dome_b : filter_linear, repeat_disable;
uniform float dome_blend = 0.0;
// Metres the clouds moved since each dome was painted.
uniform vec2 dome_shift_a = vec2(0.0);
uniform vec2 dome_shift_b = vec2(0.0);
uniform sampler2D moon_map : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D milky_way : filter_linear, repeat_enable;
uniform vec3 sun_light = vec3(2.0);
uniform vec3 moon_light = vec3(0.1);
uniform mat3 star_basis = mat3(1.0);
uniform float star_level = 0.0;
uniform float star_time = 0.0;
uniform vec3 ground_color = vec3(0.12, 0.11, 0.09);
uniform vec3 city_glow = vec3(0.0);
uniform vec3 city_direction = vec3(0.0, 0.0, -1.0);
uniform vec3 flash_direction = vec3(0.0, 0.3, 1.0);
uniform float flash = 0.0;

const float SUN_RADIUS = 0.0098;
const float MOON_RADIUS = 0.0175;
const float DOME_RIM = 0.965;

vec4 dome_sample(sampler2D dome, vec3 dir, vec2 shift) {
	vec3 from = dir;
	if (dir.y > 0.02) {
		vec2 place = dir.xz * (1700.0 / dir.y) - shift;
		from = normalize(vec3(place.x, 1700.0, place.y));
	}
	vec2 disc = from.xz / (1.0 + max(from.y, 0.0));
	return texture(dome, disc * DOME_RIM * 0.5 + 0.5);
}

float hash13(vec3 p) {
	p = fract(p * 0.1031);
	p += dot(p, p.zyx + 31.32);
	return fract((p.x + p.y) * p.z);
}

vec3 stars(vec3 dir, float cells, float share, float size) {
	vec3 p = dir * cells;
	vec3 cell = floor(p);
	float seed = hash13(cell);
	if (seed > share) {
		return vec3(0.0);
	}
	vec3 offset = vec3(hash13(cell + 7.1), hash13(cell + 13.7), hash13(cell + 29.3)) * 0.6 + 0.2;
	float gap = length(cross(dir, normalize(cell + offset)));
	float power = pow(hash13(cell + 3.3), 7.0) * 5.0 + 0.10;
	float spark = 0.82 + 0.18 * sin(star_time * (3.0 + 5.0 * seed / share) + seed * 900.0);
	float warm = hash13(cell + 51.0);
	vec3 tint = mix(vec3(0.72, 0.84, 1.0), vec3(1.0, 0.86, 0.68), warm * warm);
	return tint * power * spark * exp(-pow(gap / size, 2.0));
}

vec3 night_sky(vec3 dir) {
	vec3 d = star_basis * dir;
	vec3 color = stars(d, 95.0, 0.30, 0.00085) + stars(d.zxy, 170.0, 0.34, 0.0006) * 0.45;
	vec3 pole = normalize(vec3(0.45, 0.35, 0.82));
	vec3 side = normalize(cross(pole, vec3(0.0, 1.0, 0.0)));
	vec3 front = cross(side, pole);
	float height = dot(d, pole);
	vec2 band = vec2(atan(dot(d, side), dot(d, front)) / TAU, height * 0.5 + 0.5);
	vec2 dust = textureLod(milky_way, band, 0.0).rg;
	color += mix(vec3(0.62, 0.72, 1.0), vec3(1.0, 0.86, 0.72), dust.r) * dust.r * 0.075;
	return color;
}

vec4 moon_disc(vec3 dir) {
	vec3 side = normalize(cross(moon_direction, vec3(0.0, 1.0, 0.01)));
	vec3 up = cross(side, moon_direction);
	vec2 at = vec2(dot(dir, side), dot(dir, up)) / MOON_RADIUS;
	float r2 = dot(at, at);
	if (r2 > 1.0 || dot(dir, moon_direction) < 0.0) {
		return vec4(0.0);
	}
	vec3 normal = side * at.x + up * at.y - moon_direction * sqrt(1.0 - r2);
	float lit = smoothstep(-0.04, 0.22, dot(normal, sun_direction));
	vec4 map = textureLod(moon_map, vec2(at.x, -at.y) * 0.5 + 0.5, 0.0);
	return vec4(map.rgb * (lit * 1.6 + 0.006), map.a);
}

void sky() {
	vec3 dir = EYEDIR;
	vec3 color = atmo_sky(dir);
	float glow = exp(-max(dir.y, 0.0) * 7.0);
	vec2 flat_dir = normalize(dir.xz + vec2(0.00001));
	glow *= 0.45 + 0.55 * max(dot(flat_dir, city_direction.xz), 0.0);
	color += city_glow * glow;
	vec4 clouds = mix(dome_sample(dome_a, dir, dome_shift_a),
			dome_sample(dome_b, dir, dome_shift_b), dome_blend);
	clouds *= smoothstep(-0.012, 0.012, dir.y);
	float open = 1.0 - clouds.a;
	if (!AT_CUBEMAP_PASS && dir.y > -0.02) {
		float clear_air = smoothstep(-0.005, 0.03, dir.y);
		vec4 moon = moon_disc(dir);
		if (star_level > 0.001) {
			color += night_sky(dir) * star_level * smoothstep(0.0, 0.35, dir.y) * (1.0 - moon.a);
		}
		float moon_seen = clamp(dot(moon_light, vec3(6.0)), 0.0, 1.0);
		color = mix(color, color * 0.4 + moon.rgb * moon_seen, moon.a * clear_air * moon_seen);
		float gap = length(dir - sun_direction);
		float disc = 1.0 - smoothstep(SUN_RADIUS * 0.86, SUN_RADIUS, gap);
		color += sun_light * disc * clear_air * 34.0;
		color += sun_light * 0.35 * exp(-gap * 55.0) * clear_air;
	}
	// City light and lightning also reach the clouds.
	color = color * open + clouds.rgb;
	color += city_glow * clouds.a * (0.25 + 0.75 * glow);
	float near_bolt = exp(-length(dir - flash_direction) * 2.4);
	color += vec3(0.62, 0.74, 1.0) * flash * (near_bolt * 1.6 + 0.12) * (0.25 + clouds.a);
	if (dir.y < 0.0) {
		// Ground bounce for ambient light; the horizon itself stays seamless.
		color = mix(color, ground_color, smoothstep(0.02, 0.45, -dir.y));
	}
	COLOR = color;
}
