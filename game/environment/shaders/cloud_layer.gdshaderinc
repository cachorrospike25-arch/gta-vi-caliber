// Cloud field shared by the dome (picture) and anything that needs to know
// where the clouds are. Lengths in metres, camera at sea level.

uniform sampler3D cloud_noise : filter_linear, repeat_enable;
uniform sampler2D cloud_map : filter_linear, repeat_enable;
// How far the wind has carried the clouds (x, z) and how they boil (y).
uniform vec3 cloud_offset = vec3(0.0);
uniform float cloud_cover = 0.35;
// 0 fair-weather cumulus .. 1 storm deck.
uniform float cloud_weight = 0.0;

const float CLOUD_PLANET = 900000.0;
const float CLOUD_BASE = 1150.0;

float cloud_depth() {
	return mix(1500.0, 3100.0, cloud_weight);
}

float cloud_remap(float value, float low) {
	return clamp((value - low) / max(1.0 - low, 0.001), 0.0, 1.0);
}

// Extinction 0..1 at a point; `fine` adds the eroded edges.
float cloud_density(vec3 point, bool fine) {
	float altitude = point.y + dot(point.xz, point.xz) / (2.0 * CLOUD_PLANET);
	float h = (altitude - CLOUD_BASE) / cloud_depth();
	if (h <= 0.0 || h >= 1.0) {
		return 0.0;
	}
	vec2 place = point.xz + cloud_offset.xz;
	vec2 map = textureLod(cloud_map, place / 21000.0, 0.0).rg;
	float local = clamp((map.r - (1.0 - cloud_cover)) / 0.32, 0.0, 1.0);
	local = max(local, smoothstep(0.86, 1.0, cloud_cover) * 0.8);
	if (local <= 0.0) {
		return 0.0;
	}
	// Flat bases, tops that rise where the cloud is strong.
	float top = mix(0.22 + 0.2 * map.g, 0.62 + 0.38 * map.g, local * local);
	top = mix(top, 1.0, cloud_weight * 0.7);
	float profile = smoothstep(0.0, 0.07, h) * (1.0 - smoothstep(top * 0.45, top, h));
	vec3 uvw = vec3(place, altitude * 2.0).xyz / 5200.0 + vec3(0.0, 0.0, cloud_offset.y);
	float shape = textureLod(cloud_noise, uvw, 0.0).r;
	float density = cloud_remap(shape * profile, 1.0 - mix(0.38, 0.86, local)) * mix(0.5, 1.0, local);
	if (fine && density > 0.0) {
		vec2 bits = textureLod(cloud_noise, uvw * vec3(5.3, 5.3, 5.3) + vec3(0.13, 0.7, 0.0), 0.0).gb;
		float edge = bits.x * 0.62 + bits.y * 0.38;
		edge = mix(edge, 1.0 - edge, clamp(h * 6.0, 0.0, 1.0));
		density = cloud_remap(density, edge * mix(0.42, 0.24, cloud_weight));
	}
	return density;
}
