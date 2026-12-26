// Clear sky of Ilhavera: reads the atlas made by tools/environment/atmosphere.py.
// Shared by the sky, the cloud dome and the water. The rig sets the uniforms.

uniform sampler2D atmosphere_atlas : filter_linear, repeat_disable;
// x, y: tiles to mix, z: blend.
uniform vec3 sun_slice = vec3(30.0, 30.0, 0.0);
uniform vec3 moon_slice = vec3(0.0);
uniform vec3 sun_direction = vec3(0.0, 1.0, 0.0);
uniform vec3 moon_direction = vec3(0.0, -1.0, 0.0);
uniform float sky_level = 0.25;
uniform float moon_sky_level = 0.0;
// Extra sea haze from the weather, 0..1.
uniform float haze = 0.0;
uniform vec3 night_glow = vec3(0.0021, 0.0034, 0.0066);

const vec2 ATMO_TILE = vec2(32.0, 64.0);
const vec2 ATMO_SIZE = vec2(256.0, 640.0);
const vec2 ATMO_HALF = vec2(0.0, 320.0);
const float ATMO_G = 0.76;
const float ATMO_PI = 3.14159265;

vec3 atmo_fetch(vec2 inner, vec3 slice, vec2 shift) {
	vec2 a = vec2(mod(slice.x, 8.0), floor(slice.x / 8.0)) * ATMO_TILE + inner + shift;
	vec2 b = vec2(mod(slice.y, 8.0), floor(slice.y / 8.0)) * ATMO_TILE + inner + shift;
	return mix(texture(atmosphere_atlas, a / ATMO_SIZE).rgb,
			texture(atmosphere_atlas, b / ATMO_SIZE).rgb, slice.z);
}

// Radiance of the clear sky lit by one body, for a mean radiance of 1.
vec3 atmo_body(vec3 dir, vec3 body, vec3 slice, float glow) {
	float up = max(dir.y, 0.0);
	float flat_view = max(length(dir.xz), 0.0001);
	float flat_body = max(length(body.xz), 0.0001);
	float cosine = clamp(dot(dir.xz, body.xz) / (flat_view * flat_body), -1.0, 1.0);
	vec2 inner = vec2(acos(cosine) / ATMO_PI, sqrt(asin(min(up, 1.0)) / (0.5 * ATMO_PI)));
	inner = inner * (ATMO_TILE - 1.0) + 0.5;
	vec3 color = atmo_fetch(inner, slice, vec2(0.0));
	float along = dot(normalize(vec3(dir.x, up, dir.z)), body);
	float wide = 1.0 + ATMO_G * ATMO_G - 2.0 * ATMO_G * along;
	float phase = (1.0 - ATMO_G * ATMO_G) / (4.0 * ATMO_PI * wide * sqrt(wide));
	return color + atmo_fetch(inner, slice, ATMO_HALF) * phase * glow;
}

// Clear sky without sun disc, stars and clouds. Below the horizon it returns
// the horizon itself, so far water and fog meet the sky without a line.
vec3 atmo_sky(vec3 dir) {
	vec3 color = night_glow * (1.0 + 0.6 * pow(1.0 - clamp(dir.y, 0.0, 1.0), 6.0));
	if (sky_level > 0.0) {
		color += atmo_body(dir, sun_direction, sun_slice, 0.62) * sky_level;
	}
	if (moon_sky_level > 0.0) {
		color += atmo_body(dir, moon_direction, moon_slice, 0.6) * moon_sky_level;
	}
	// Maresia: salt haze that whitens the lowest degrees over the sea.
	float low = exp(-max(dir.y, 0.0) * mix(16.0, 5.0, haze));
	float grey = dot(color, vec3(0.2126, 0.7152, 0.0722));
	return mix(color, vec3(grey) * vec3(1.02, 1.0, 0.98), low * mix(0.22, 0.6, haze));
}
