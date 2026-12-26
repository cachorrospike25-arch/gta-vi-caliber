// Everything solid that is not a window grid or the ground: details,
// furniture, props. UV in metres (v up).
// CUSTOM0: wall layer (+128 = never wet), roughness override (0 = texture),
// metallic, emission (1..127 only at night, 128..255 always).
#include "common.gdshaderinc"

uniform sampler2DArray wall_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray wall_nrm : filter_linear_mipmap_anisotropic, repeat_enable;

varying vec3 paint;
varying float shade;
varying float sky;
varying flat ivec4 code;

#ifdef INSTANCED
uniform vec4 lod_range = vec4(-2.0, -1.0, 1000000.0, 1000001.0);
#endif
#ifdef SIGNAL
uniform float signal_time = 0.0;
#endif

void vertex() {
	code = ivec4(CUSTOM0 * 255.0 + 0.5);
	paint = to_linear(COLOR.rgb);
	shade = COLOR.a;
	if (abs(NORMAL.y) > 0.9) {
		TANGENT = vec3(1.0, 0.0, 0.0);
		BINORMAL = vec3(0.0, 0.0, -sign(NORMAL.y));
	} else {
		TANGENT = normalize(cross(vec3(0.0, 1.0, 0.0), NORMAL));
		BINORMAL = cross(NORMAL, TANGENT);
	}
	vec3 up_normal = NORMAL;
#ifdef INSTANCED
	// The main camera, also while the shadow maps are drawn.
	float gap = distance(MODEL_MATRIX[3].xyz, MAIN_CAM_INV_VIEW_MATRIX[3].xyz);
	float keep = step(lod_range.y, gap) * step(gap, lod_range.w);
	VERTEX *= keep;
	up_normal = mat3(MODEL_MATRIX) * NORMAL;
#endif
#ifdef SIGNAL
	// Lamp heads: code.w 1 = red, 2 = yellow, 3 = green. INSTANCE_CUSTOM.x is
	// the phase shift of this approach in seconds / 32.
	int lamp = code.w;
	if (lamp > 0 && lamp < 8) {
		float phase = mod(signal_time + INSTANCE_CUSTOM.x * 32.0, 32.0);
		bool walk = lamp > 3;
		bool on = false;
		if (lamp == 3) { on = phase < 12.0; }
		if (lamp == 2) { on = phase >= 12.0 && phase < 14.5; }
		if (lamp == 1) { on = phase >= 14.5; }
		// Pedestrian faces: 4 = walk, 5 = wait. Walk while cars have red.
		if (lamp == 4) { on = phase > 16.5 && phase < 26.0 || (phase >= 26.0 && fract(phase * 1.5) < 0.5 && phase < 29.0); }
		if (lamp == 5) { on = phase <= 16.5 || phase >= 29.0; }
		code.w = on ? 255 : 0;
		paint *= on ? 1.0 : 0.12;
	}
#endif
	sky = clamp(up_normal.y, 0.0, 1.0);
}

void fragment() {
	bool dry = (code.x & 128) != 0;
	int id = code.x & 127;
	float layer = float(id);
	vec2 uv = vec2(UV.x, -UV.y) / WALL_METRES[id & 31];
	vec3 base = texture(wall_albedo, vec3(uv, layer)).rgb * paint;
	vec3 nrm = texture(wall_nrm, vec3(uv, layer)).xyz;
	float rough = code.y > 0 ? float(code.y) / 255.0 : nrm.z;
	float metal = float(code.z) / 255.0;
	float wet = dry ? 0.0 : wetness * mix(0.45, 1.0, sky);
	ALBEDO = base * mix(1.0, 0.66, wet * (1.0 - metal)) * mix(0.55, 1.0, shade);
	ROUGHNESS = mix(rough, 0.16, wet * 0.8);
	METALLIC = metal;
	SPECULAR = 0.5;
	NORMAL_MAP = vec3(nrm.xy, 1.0);
	AO = shade;
	AO_LIGHT_AFFECT = 0.3;
	if (code.w > 0) {
		float power = code.w > 127 ? float(code.w - 127) / 128.0 : float(code.w) / 127.0 * night;
		EMISSION = base * power * 3.2;
	}
}
