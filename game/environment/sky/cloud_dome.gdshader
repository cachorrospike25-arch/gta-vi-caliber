shader_type canvas_item;
render_mode unshaded, blend_disabled;
// Paints one tile of the cloud dome: the upper half of the sky, stereographic,
// zenith in the middle and horizon on the rim. RGB light (premultiplied),
// A opacity. CloudDome spreads the tiles over many frames.

#include "res://environment/shaders/atmosphere.gdshaderinc"
#include "res://environment/shaders/cloud_layer.gdshaderinc"

uniform float dome_size = 1024.0;
uniform vec3 light_direction = vec3(0.0, 1.0, 0.0);
uniform vec3 light_color = vec3(2.0);
uniform vec3 ambient_top = vec3(0.3);
uniform vec3 ambient_bottom = vec3(0.2);
uniform int march_steps = 56;
uniform int light_steps = 5;
uniform float jitter = 0.0;
uniform float cirrus_amount = 0.6;

const float RIM = 0.965;
const float SIGMA = 0.021;

float phase_hg(float cosine, float g) {
	float k = 1.0 + g * g - 2.0 * g * cosine;
	return (1.0 - g * g) / (k * sqrt(k));
}

// Distance to the shell `height` metres above the sea (curved like the Earth).
float shell_distance(vec3 dir, float height) {
	float b = dir.y * CLOUD_PLANET;
	return sqrt(b * b + 2.0 * CLOUD_PLANET * height + height * height) - b;
}

float light_depth(vec3 point) {
	float sum = 0.0;
	float reach = 36.0;
	float last = 0.0;
	for (int i = 0; i < light_steps; i++) {
		float at = mix(last, reach, 0.6);
		sum += cloud_density(point + light_direction * at, i < 2) * (reach - last);
		last = reach;
		reach *= 2.3;
	}
	return sum * SIGMA;
}

vec4 march(vec3 dir, vec2 pixel) {
	float near = shell_distance(dir, CLOUD_BASE);
	float far = shell_distance(dir, CLOUD_BASE + cloud_depth());
	far = min(far, near + 16000.0);
	if (near > 52000.0) {
		return vec4(0.0);
	}
	float stride = (far - near) / float(march_steps);
	float noise = fract(52.9829189 * fract(dot(pixel, vec2(0.06711056, 0.00583715))) + jitter);
	float t = near + stride * noise;
	float cosine = dot(dir, light_direction);
	// Forward glow for silver linings, a little back scatter for body.
	float sharp = mix(phase_hg(cosine, 0.72), phase_hg(cosine, -0.18), 0.45);
	float soft = mix(phase_hg(cosine, 0.35), 1.0, 0.5);
	float through = 1.0;
	vec3 light = vec3(0.0);
	float weight_sum = 0.0;
	float distance_sum = 0.0;
	for (int i = 0; i < march_steps; i++) {
		vec3 point = dir * t;
		float density = cloud_density(point, true);
		if (density > 0.002) {
			float altitude = point.y + dot(point.xz, point.xz) / (2.0 * CLOUD_PLANET);
			float h = clamp((altitude - CLOUD_BASE) / cloud_depth(), 0.0, 1.0);
			float depth = light_depth(point);
			// Three scattering orders: each one softer, dimmer, less directional.
			float lit = 0.34 * sharp * exp(-depth);
			lit += 0.30 * soft * exp(-depth * 0.32);
			lit += 0.20 * exp(-depth * 0.09);
			float powder = 1.0 - 0.55 * exp(-density * 9.0) * (1.0 - max(cosine, 0.0));
			vec3 ambient = mix(ambient_bottom, ambient_top, h) * mix(0.55, 1.0, h);
			vec3 source = light_color * lit * powder + ambient;
			float step_through = exp(-density * SIGMA * stride);
			float gain = through * (1.0 - step_through);
			light += source * gain;
			weight_sum += gain;
			distance_sum += t * gain;
			through *= step_through;
			if (through < 0.01) {
				break;
			}
		}
		t += stride;
	}
	float opacity = 1.0 - through;
	if (opacity <= 0.0) {
		return vec4(0.0);
	}
	float gone = distance_sum / max(weight_sum, 0.0001);
	float fade = 1.0 - exp(-pow(gone / mix(30000.0, 9000.0, haze), 1.35));
	light = mix(light, atmo_sky(dir) * opacity, fade);
	opacity *= 1.0 - smoothstep(40000.0, 52000.0, gone);
	light *= 1.0 - smoothstep(40000.0, 52000.0, gone);
	return vec4(light, opacity);
}

vec4 cirrus(vec3 dir) {
	float reach = shell_distance(dir, 8200.0);
	vec2 place = (dir.xz * reach + cloud_offset.xz * 1.6) / 52000.0;
	float fibre = texture(cloud_map, place).b;
	fibre *= 0.55 + 0.45 * texture(cloud_map, place * 5.3 + 0.37).b;
	float opacity = clamp(fibre * cirrus_amount, 0.0, 1.0) * smoothstep(0.02, 0.2, dir.y);
	float cosine = dot(dir, light_direction);
	float phase = mix(phase_hg(cosine, 0.6), 1.0, 0.65);
	vec3 light = light_color * 0.30 * phase + ambient_top * 0.6;
	float fade = 1.0 - exp(-reach / 60000.0);
	return vec4(mix(light, atmo_sky(dir), fade * 0.7) * opacity, opacity);
}

void fragment() {
	vec2 disc = (FRAGCOORD.xy / dome_size * 2.0 - 1.0) / RIM;
	float r2 = dot(disc, disc);
	COLOR = vec4(0.0);
	if (r2 < 1.12) {
		vec3 dir = vec3(2.0 * disc.x, 1.0 - r2, 2.0 * disc.y) / (1.0 + r2);
		dir = normalize(vec3(dir.x, max(dir.y, 0.004), dir.z));
		vec4 low = march(dir, FRAGCOORD.xy);
		vec4 high = cirrus(dir);
		COLOR = vec4(low.rgb + high.rgb * (1.0 - low.a), 1.0 - (1.0 - low.a) * (1.0 - high.a));
	}
}
