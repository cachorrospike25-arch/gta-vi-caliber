shader_type spatial;
// Every garment. detail_map: RG folds and seams, B cavity, A trim mask.
// UV2 holds the flat pattern in metres, so weave and prints keep their size.
render_mode cull_disabled, diffuse_burley;

uniform sampler2D detail_map : hint_default_white, repeat_disable, filter_linear_mipmap_anisotropic;
uniform sampler2D weave_map : hint_default_white, repeat_enable, filter_linear_mipmap;
uniform sampler2D motifs : hint_default_black, repeat_enable, filter_linear_mipmap;
uniform sampler2D prints : source_color, hint_default_transparent, repeat_disable, filter_linear_mipmap;
uniform float weave_tiles = 30.0;
uniform float weave_strength = 0.6;
uniform float roughness = 0.88;
uniform float specular = 0.25;
uniform float sheen = 0.25;
uniform float metal = 0.0;
// Height of the chest and back prints in pattern metres.
uniform float print_height = 1.28;

instance uniform vec4 color_a : source_color = vec4(0.5, 0.5, 0.5, 1.0);
instance uniform vec4 color_b : source_color = vec4(0.4, 0.4, 0.4, 1.0);
instance uniform vec4 color_c : source_color = vec4(0.9, 0.9, 0.9, 1.0);
// x motif, y motif scale, z chest print, w back print (0 = none)
instance uniform vec4 pattern = vec4(0.0);
// x tuck under another layer, y hide sleeves, z wear, w wetness
instance uniform vec4 layer = vec4(0.0);

varying vec4 parts;

void vertex() {
	parts = COLOR;
	VERTEX -= NORMAL * COLOR.a * 0.05 * 0.78 * layer.x;
	if (layer.y > 0.5 && COLOR.g > 0.5) {
		VERTEX = vec3(0.0 / 0.0);
	}
}

float band(float x, float width) {
	float edge = fwidth(x) + 0.0005;
	float d = abs(fract(x) - 0.5);
	return smoothstep(width * 0.5 + edge, width * 0.5 - edge, d);
}

float motif_mask(int kind, vec2 p, float scale) {
	vec2 q = p * scale;
	if (kind == 1) {
		return band(q.y * 22.0, 0.5);
	}
	if (kind == 2) {
		return band(q.x * 45.0, 0.22);
	}
	if (kind == 3) {
		float a = band(q.x * 14.0, 0.45);
		float b = band(q.y * 14.0, 0.45);
		return (a + b) * 0.4 + band(q.x * 14.0 + 0.5, 0.08) * 0.35 + band(q.y * 14.0 + 0.5, 0.08) * 0.35;
	}
	if (kind == 4) {
		vec2 cell = q * 38.0;
		cell.x += 0.5 * mod(floor(cell.y), 2.0);
		float d = length(fract(cell) - 0.5);
		return smoothstep(0.24 + fwidth(cell.y), 0.24 - fwidth(cell.y), d);
	}
	if (kind == 9) {
		// Wide chest band.
		return smoothstep(0.052, 0.050, abs(p.y - print_height - 0.01));
	}
	vec4 tile = texture(motifs, q * 3.4);
	return kind == 5 ? tile.r : kind == 6 ? tile.g : kind == 7 ? tile.b : tile.a;
}

vec4 stamp(float index, vec2 p, vec2 size) {
	vec2 q = p / size + 0.5;
	if (index < 0.5 || q.x < 0.0 || q.x > 1.0 || q.y < 0.0 || q.y > 1.0) {
		return vec4(0.0);
	}
	float cell = index - 1.0;
	vec2 corner = vec2(mod(cell, 4.0), floor(cell / 4.0));
	return textureLod(prints, (corner + vec2(q.x, 1.0 - q.y)) / 4.0, 0.0);
}

void fragment() {
	vec4 detail = texture(detail_map, UV);
	vec2 metres = vec2(UV2.x, UV2.y);
	vec2 thread = metres * weave_tiles;
	vec3 weave = texture(weave_map, thread).rgb;
	// Threads thinner than a few pixels would only shimmer.
	float footprint = max(length(dFdx(thread)), length(dFdy(thread)));
	float weaving = weave_strength * (1.0 - smoothstep(0.008, 0.026, footprint));
	vec3 base = color_a.rgb;
	int kind = int(pattern.x + 0.5);
	if (kind > 0 && parts.r < 0.5) {
		float mask = clamp(motif_mask(kind, metres, max(pattern.y, 0.05)), 0.0, 1.0);
		base = mix(base, color_c.rgb, mask);
	}
	base = mix(base, color_b.rgb, detail.a);
	base = mix(base, color_c.rgb, step(0.5, parts.r));
	if (parts.b > 0.9) {
		vec4 ink = stamp(pattern.z, metres - vec2(0.0, print_height), vec2(0.23));
		base = mix(base, ink.rgb, ink.a * 0.92);
	} else if (parts.b > 0.4) {
		vec4 ink = stamp(pattern.w, metres - vec2(0.0, print_height + 0.02), vec2(0.30));
		base = mix(base, ink.rgb, ink.a * 0.92);
	}
	// 0.8 is neutral: worn places are brighter.
	float cavity = detail.b * 1.25 * mix(1.0, weave.b * 0.6 + 0.55, weaving);
	// Worn cloth fades on the folds and collects dirt in the cavities.
	base = mix(base, base * 1.25 + 0.02, layer.z * smoothstep(0.86, 1.0, detail.b) * 0.5);
	base *= mix(1.0, 0.70, layer.w);
	float facing = FRONT_FACING ? 1.0 : 0.45;
	ALBEDO = base * cavity * facing;
	vec2 slope = (detail.rg * 2.0 - 1.0) + (weave.rg * 2.0 - 1.0) * weaving;
	NORMAL_MAP = vec3(slope * 0.5 + 0.5, 1.0);
	NORMAL_MAP_DEPTH = 1.0;
	ROUGHNESS = mix(roughness, 0.35, layer.w * 0.8);
	SPECULAR = specular;
	METALLIC = metal;
	RIM = sheen;
	RIM_TINT = 0.7;
	AO = detail.b;
}
