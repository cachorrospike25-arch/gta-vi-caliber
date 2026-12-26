shader_type spatial;
// Eyeballs, teeth and tongue in one surface. UV is the direction from the
// centre of the eye, so the iris can look around without bones.
render_mode diffuse_burley;

instance uniform vec4 iris_color : source_color, instance_index(6) = vec4(0.20, 0.10, 0.045, 1.0);
// x yaw, y pitch (radians, small), z pupil size, w redness
instance uniform vec4 gaze : instance_index(7) = vec4(0.0, 0.0, 0.4, 0.15);

uniform float iris_size = 0.42;

varying vec3 parts;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float value_noise(vec2 p) {
	vec2 cell = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = mix(hash(cell), hash(cell + vec2(1.0, 0.0)), f.x);
	float b = mix(hash(cell + vec2(0.0, 1.0)), hash(cell + vec2(1.0, 1.0)), f.x);
	return mix(a, b, f.y);
}

void vertex() {
	parts = COLOR.rgb;
}

void fragment() {
	if (parts.r < 0.5) {
		bool tooth = parts.g > 0.5;
		ALBEDO = tooth ? vec3(0.66, 0.61, 0.50) : vec3(0.36, 0.09, 0.08);
		ROUGHNESS = tooth ? 0.25 : 0.4;
		// Inside a mouth there is little light.
		AO = 0.35;
		AO_LIGHT_AFFECT = 0.8;
	} else {
		vec2 look = vec2(UV.x, 1.0 - UV.y) * 2.0 - 1.0;
		vec2 off = look - gaze.xy;
		float r = length(off) / iris_size;
		float angle = atan(off.y, off.x);
		float fibre = value_noise(vec2(angle * 9.0, r * 2.2)) * 0.6 + value_noise(vec2(angle * 26.0, r * 3.0)) * 0.4;
		vec3 iris = iris_color.rgb * (0.55 + fibre * 1.15);
		float ring = smoothstep(0.80, 1.0, r);
		iris = mix(iris, iris_color.rgb * 0.18, ring);
		float inner = smoothstep(0.62, 0.40, r) * smoothstep(gaze.z - 0.05, gaze.z + 0.10, r);
		iris = mix(iris, iris_color.rgb * vec3(1.9, 1.5, 1.1) + 0.02, inner * 0.35);
		float pupil = smoothstep(gaze.z + 0.05, gaze.z - 0.04, r);
		iris = mix(iris, vec3(0.004), pupil);
		vec3 white = vec3(0.60, 0.55, 0.51);
		float veins = smoothstep(0.62, 0.9, value_noise(off * 14.0 + 3.0)) * smoothstep(1.2, 2.0, r);
		white = mix(white, vec3(0.62, 0.22, 0.18), veins * 0.35 * gaze.w + 0.10 * gaze.w * smoothstep(1.4, 2.1, r));
		float edge = smoothstep(1.06, 0.94, r);
		ALBEDO = mix(white, iris, edge);
		// Lids shade the top of the ball and both corners.
		float lid = smoothstep(0.50, 0.02, look.y) * smoothstep(-0.75, -0.25, look.y) * smoothstep(0.95, 0.45, abs(look.x));
		ALBEDO *= mix(vec3(0.34, 0.27, 0.25), vec3(1.0), lid);
		ROUGHNESS = mix(0.22, 0.05, edge);
		SPECULAR = 0.65;
		CLEARCOAT = 0.8;
		CLEARCOAT_ROUGHNESS = 0.04;
	}
}
