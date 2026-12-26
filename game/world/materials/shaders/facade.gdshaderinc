// Building walls: textured wall plus a grid of windows with real parallax
// depth, frames, curtains, rooms and per-window lights.
// UV: window cells (x) and floors (y). UV2: cell size in metres.
// CUSTOM0: wall layer, style row, seed, flags (1 = starts at the pavement).
#include "common.gdshaderinc"

uniform sampler2DArray wall_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray wall_nrm : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D styles : filter_nearest, repeat_disable;

varying vec3 paint;
varying float shade;
varying flat vec4 s0; // margin x, sill, head, recess
varying flat vec4 s1; // frame colour, frame width
varying flat vec4 s2; // panes x, panes y, type, use class
varying flat vec4 s3; // glass tint, mirror
varying flat vec4 s4; // shutter chance, curtain chance, wall gloss, wall metal
varying flat vec2 cell_size;
varying flat float layer;
varying flat float seed;
varying flat float grounded;

#ifdef FAR
uniform sampler2D tile_mask : filter_nearest, repeat_disable;
#endif

const float T_WINDOW = 0.0;
const float T_CURTAIN_WALL = 1.0;
const float T_SHOP = 2.0;
const float T_ROLLER = 3.0;
const float T_BLIND = 4.0;
const float T_COBOGO = 5.0;
const float T_SASH = 6.0;

void vertex() {
	ivec4 code = ivec4(CUSTOM0 * 255.0 + 0.5);
	layer = float(code.x & 127);
	seed = float(code.z);
	grounded = float(code.w & 1);
	s0 = texelFetch(styles, ivec2(code.y, 0), 0);
	s1 = texelFetch(styles, ivec2(code.y, 1), 0);
	s2 = texelFetch(styles, ivec2(code.y, 2), 0);
	s3 = texelFetch(styles, ivec2(code.y, 3), 0);
	s4 = texelFetch(styles, ivec2(code.y, 4), 0);
	s1.rgb = to_linear(s1.rgb);
	s3.rgb = to_linear(s3.rgb);
	paint = to_linear(COLOR.rgb);
	shade = COLOR.a;
	cell_size = UV2;
	TANGENT = normalize(cross(vec3(0.0, 1.0, 0.0), NORMAL));
	BINORMAL = vec3(0.0, 1.0, 0.0);
#ifdef FAR
	vec2 tile = floor((VERTEX.xz - NORMAL.xz * 0.5 + 4096.0) / 128.0);
	if (texelFetch(tile_mask, ivec2(tile), 0).r > 0.5) {
		VERTEX = vec3(0.0, -500.0, 0.0);
	}
#endif
}

vec3 lamp_colour(float h, float use) {
	if (use > 0.5 && use < 1.5) {
		return mix(vec3(0.95, 0.97, 1.0), vec3(1.0, 0.86, 0.66), h);
	}
	if (h > 0.9) {
		return vec3(0.42, 0.62, 1.0); // television
	}
	return mix(vec3(1.0, 0.62, 0.3), vec3(1.0, 0.84, 0.6), h);
}

float lit_for(float use) {
	if (use < 0.5) { return lit_share.x; }
	if (use < 1.5) { return lit_share.y; }
	if (use < 2.5) { return lit_share.z; }
	if (use < 3.5) { return lit_share.w; }
	return 0.0;
}

#ifndef FAR
// Colour of a box room seen through the glass. q: entry point (m), d: ray.
vec3 room(vec2 q, vec3 d, vec2 size, float h, float use, float light, vec3 lamp) {
	float deep = use > 1.5 && use < 2.5 ? 7.0 : 4.2;
	float tz = deep / max(-d.z, 0.02);
	float tx = (d.x > 0.0 ? size.x - q.x : -q.x) / (abs(d.x) < 1e-4 ? 1e-4 : d.x);
	float ty = (d.y > 0.0 ? size.y - q.y : -q.y) / (abs(d.y) < 1e-4 ? 1e-4 : d.y);
	float t = min(tz, min(tx, ty));
	vec3 hit = vec3(q + d.xy * t, -d.z * t);
	vec3 tone = mix(vec3(0.62, 0.55, 0.44), vec3(0.5, 0.58, 0.6), h);
	vec3 colour;
	if (t == tz) {
		if (use > 1.5 && use < 2.5) {
			colour = textureLod(wall_albedo, vec3(hit.x * 0.45 + h, -hit.y * 0.45, 22.0), 1.0).rgb * 1.3;
		} else {
			// Furniture and pictures as simple blocks on the back wall.
			vec2 g = vec2(hit.x / size.x, hit.y);
			float cabinet = step(g.y, 0.9 + h * 1.1) * step(h * 0.4, g.x) * step(g.x, h * 0.4 + 0.45);
			float frame = step(abs(g.x - 0.72 + h * 0.2), 0.12) * step(abs(g.y - 1.75), 0.3);
			colour = mix(tone, tone * vec3(0.42, 0.34, 0.28), cabinet);
			colour = mix(colour, vec3(0.2, 0.32, 0.36) + h * 0.3, frame);
		}
	} else if (t == tx) {
		colour = tone * 0.8;
		if (use > 1.5 && use < 2.5) {
			colour = textureLod(wall_albedo, vec3(hit.z * 0.45, -hit.y * 0.45, 22.0), 1.5).rgb;
		}
	} else if (d.y > 0.0) {
		float panel = step(abs(hit.x - size.x * 0.5), 0.35) * step(abs(hit.z - deep * 0.45), 0.8);
		colour = vec3(0.75) + panel * light * 3.0;
	} else {
		colour = mix(vec3(0.24, 0.16, 0.1), vec3(0.3, 0.3, 0.3), step(0.5, use));
	}
	vec3 source = vec3(size.x * 0.5, size.y - 0.3, deep * 0.45);
	float fall = 1.0 / (0.55 + 0.16 * dot(hit - source, hit - source));
	float daylight = 0.10 * (1.0 - night) / (1.0 + hit.z * 0.8);
	return colour * (lamp * light * fall + daylight);
}
#endif

void fragment() {
	vec2 metres = UV * cell_size;
	vec2 px = fwidth(UV);
	vec2 mpx = px * cell_size;
	float coarse = max(px.x, px.y);
	float near = 1.0 - smoothstep(0.1, 0.35, coarse);
	int id = int(layer + 0.5);

	// --- wall ---
	vec2 wall_uv = vec2(metres.x + seed * 0.37, -metres.y) / WALL_METRES[id];
	vec3 wall = texture(wall_albedo, vec3(wall_uv, layer)).rgb;
	if (id == 1) {
		wall = mix(vec3(dot(wall, vec3(0.34))) + 0.12, wall, 0.45); // softer stains
	}
	wall *= paint;
	vec2 big = vec2(metres.x + seed * 7.0, metres.y);
	float clouds = texture(noise_tex, big * 0.021).r;
	float streak = texture(noise_tex, vec2(big.x * 0.11, big.y * 0.018)).b;
	wall *= 0.86 + 0.22 * clouds;
	wall *= 1.0 - 0.2 * streak * (1.0 - s4.z);
	wall *= 1.0 - 0.28 * grounded * (1.0 - smoothstep(0.0, 0.9 + clouds, metres.y));
	float rough = 0.85;
	vec3 bump = vec3(0.5, 0.5, 1.0);
#ifndef FAR
	vec3 nrm = texture(wall_nrm, vec3(wall_uv, layer)).xyz;
	rough = nrm.z;
	bump.xy = nrm.xy;
#endif
	rough = mix(rough, 0.12, s4.z);
	float metal = s4.w;
	vec3 glow = vec3(0.0);

	// --- windows ---
	float type = s2.z;
	vec2 lo = vec2(s0.x, s0.y);
	vec2 hi = vec2(cell_size.x - s0.x, cell_size.y - s0.z);
	float cover = 0.0;
	if (type != T_BLIND) {
		cover = pulse(UV.x, lo.x / cell_size.x, hi.x / cell_size.x, px.x)
			* pulse(UV.y, lo.y / cell_size.y, hi.y / cell_size.y, px.y);
	}
	if (cover > 0.002) {
		vec2 cell = floor(UV);
		vec2 p = (UV - cell) * cell_size;
		float h1 = hash12(cell + vec2(seed, seed * 1.7));
		float h2 = hash12(cell.yx + vec2(seed * 2.3, 11.0));
		float h3 = fract(h1 * 7.13 + h2 * 3.7);
		float use = s2.w;
		float share = lit_for(use);
		// Neighbouring windows often belong to one home: switch in pairs.
		float hp = hash12(vec2(floor(cell.x * 0.5) + seed, cell.y));
		float on = step(mix(h1, hp, 0.6), share);
		on = mix(on, share, smoothstep(0.7, 2.0, coarse));
		float power = on * mix(0.22, 1.15, night);
		vec3 lamp = lamp_colour(h3, use);
		vec3 albedo = s3.rgb * 0.18;
		vec3 light_out = vec3(0.0);
		float w_rough = 0.07;
		float w_metal = s3.w;
		vec3 w_bump = vec3(0.5, 0.5, 1.0);
#ifdef FAR
		light_out = lamp * power * 0.42;
		albedo = mix(albedo, s1.rgb, 0.12);
		w_rough = 0.22;
#else
		vec3 eye = normalize(VERTEX);
		vec3 ray = vec3(dot(eye, TANGENT), dot(eye, BINORMAL), dot(eye, NORMAL));
		ray.z = min(ray.z, -0.03);
		float depth = s0.w * near;
		vec2 q = p + ray.xy / -ray.z * depth;
		vec2 inside_low = smoothstep(-mpx * 0.5, mpx * 0.5, q - lo);
		vec2 inside_high = smoothstep(-mpx * 0.5, mpx * 0.5, hi - q);
		float open = inside_low.x * inside_low.y * inside_high.x * inside_high.y;
		vec2 size = hi - lo;
		vec2 r = clamp(q, lo, hi) - lo;

		// Closed for the night, or shutters pulled in the heat of the day.
		bool shut = h2 < s4.x;
		if (type == T_SHOP) {
			shut = h2 > share * 1.25 + 0.04;
		}
		if (type == T_ROLLER) {
			shut = true;
		}
		if (type == T_COBOGO) {
			vec2 block = fract(q / 0.22) - 0.5;
			vec2 back = fract((q + ray.xy / -ray.z * 0.1) / 0.22) - 0.5;
			float bw = max(mpx.x, mpx.y) / 0.22;
			float hole = 1.0 - smoothstep(-bw, bw, max(abs(block.x) + abs(block.y) * 0.55, abs(block.y)) - 0.36);
			float through = 1.0 - smoothstep(-bw, bw, max(abs(back.x) + abs(back.y) * 0.55, abs(back.y)) - 0.36);
			hole = mix(hole, 0.5, smoothstep(0.4, 1.2, bw));
			albedo = mix(s1.rgb, s1.rgb * mix(0.4, 0.04, through), hole);
			light_out = lamp * power * 0.35 * hole * through;
			w_rough = 0.8;
			w_metal = 0.0;
		} else if (shut) {
			// Roller shutter or louvres: horizontal ribs.
			float pitch = type == T_WINDOW ? 0.07 : 0.11;
			float rib = fract(q.y / pitch);
			float keep = 1.0 - smoothstep(0.25, 0.7, mpx.y / pitch);
			vec3 metal_tone = type == T_WINDOW ? s1.rgb : mix(vec3(0.42), s1.rgb, 0.35 + 0.4 * h3);
			albedo = metal_tone * mix(0.78, 0.55 + 0.5 * rib, keep);
			w_bump = vec3(0.5, 0.5 + (rib - 0.5) * 0.5 * keep, 1.0);
			w_rough = 0.55;
			w_metal = 0.0;
		} else {
			vec2 panes = max(s2.xy, vec2(1.0));
			vec2 g = fract(r / size * panes);
			vec2 bar = (0.5 - abs(g - 0.5)) * size / panes;
			float fw = s1.w;
			vec2 border = min(r, size - r);
			float frame = max(
				1.0 - smoothstep(fw - mpx.x, fw + mpx.x, border.x),
				1.0 - smoothstep(fw - mpx.y, fw + mpx.y, border.y));
			frame = max(frame, 1.0 - smoothstep(fw * 0.45 - mpx.x, fw * 0.45 + mpx.x, bar.x));
			frame = max(frame, 1.0 - smoothstep(fw * 0.45 - mpx.y, fw * 0.45 + mpx.y, bar.y));
			frame *= clamp(1.6 - max(mpx.x, mpx.y) / max(fw, 0.01) * 0.35, 0.25, 1.0);
			vec2 inner = r + ray.xy / -ray.z * 0.1;
			vec3 inside = vec3(0.0);
			float cloth = 0.0;
			if (use < 0.5 || use > 2.5) {
				float open_part = h3 * 0.55;
				float side = min(inner.x, size.x - inner.x) / size.x;
				cloth = step(h1 * 0.93, s4.y) * step(side, 0.5 - open_part);
			} else if (use < 1.5) {
				cloth = step(size.y * (1.0 - h3 * h3 * 0.8), inner.y) * step(h1, s4.y);
			}
			inside = room(r + lo, ray, cell_size, h1, use, power, lamp);
			vec3 fabric = mix(vec3(0.72, 0.66, 0.55), vec3(0.5, 0.56, 0.58), h2);
			float fold = 0.8 + 0.2 * sin(inner.x * 46.0 + h1 * 9.0);
			vec3 curtain = fabric * fold * (lamp * power * 0.55 + 0.14 * (1.0 - night));
			inside = mix(inside, curtain, cloth);
			if (type == T_SASH) {
				// Old factory panes: some painted over, some milky.
				float ph = hash12(floor(r / size * panes) + cell * 7.0 + seed);
				inside = mix(inside, vec3(0.05, 0.06, 0.06), step(0.72, ph));
				w_rough = mix(0.12, 0.5, step(0.55, ph));
			}
			vec3 pane = s3.rgb * inside;
			float head = smoothstep(0.0, 0.25 + s0.w, size.y - r.y);
			albedo = mix(s3.rgb * 0.06, s1.rgb * mix(0.55, 1.0, head), frame);
			albedo = mix(albedo, s3.rgb, s3.w * (1.0 - frame));
			light_out = pane * (1.0 - frame) * (1.0 - s3.w * 0.65);
			w_rough = mix(w_rough, 0.5, frame);
			w_metal *= 1.0 - frame;
		}
		// Sides of the opening.
		if (open < 0.999 && depth > 0.001) {
			float tx = (ray.x > 0.0 ? hi.x - p.x : lo.x - p.x) / (abs(ray.x) < 1e-4 ? 1e-4 : ray.x);
			float ty = (ray.y > 0.0 ? hi.y - p.y : lo.y - p.y) / (abs(ray.y) < 1e-4 ? 1e-4 : ray.y);
			float along = min(tx, ty) * -ray.z / s0.w;
			vec3 reveal = wall * mix(0.95, 0.5, clamp(along, 0.0, 1.0));
			vec3 side_bump = tx < ty ? vec3(-sign(ray.x), 0.0, 0.25) : vec3(0.0, -sign(ray.y), 0.25);
			if (tx >= ty && ray.y > 0.0) {
				reveal *= 0.6; // underside of the head
			}
			albedo = mix(reveal, albedo, open);
			light_out *= open;
			w_rough = mix(0.85, w_rough, open);
			w_metal *= open;
			w_bump = mix(normalize(side_bump) * 0.5 + 0.5, w_bump, open);
		}
#endif
		wall = mix(wall, albedo, cover);
		glow = light_out * cover;
		rough = mix(rough, w_rough, cover);
		metal = mix(metal, w_metal, cover);
		bump = mix(bump, w_bump, cover);
	}

	// Street lamps wash the lowest floors at night.
	glow += wall * LAMP_WARM * 0.16 * night * grounded * exp(-metres.y * 0.32);
	float wet = wetness * 0.6;
	ALBEDO = wall * mix(1.0, 0.72, wet * (1.0 - cover)) * mix(0.55, 1.0, shade);
	ROUGHNESS = mix(rough, rough * 0.5, wet);
	METALLIC = metal;
	SPECULAR = mix(0.4, 0.7, cover);
	AO = shade;
	AO_LIGHT_AFFECT = 0.3;
#ifndef FAR
	NORMAL_MAP = vec3(bump.xy, 1.0);
	NORMAL_MAP_DEPTH = 1.0;
	if (cover > 0.5 && bump.z < 0.99) {
		vec3 n = normalize(bump * 2.0 - 1.0);
		NORMAL = normalize(TANGENT * n.x + BINORMAL * n.y + NORMAL * n.z);
		NORMAL_MAP_DEPTH = 0.0;
	}
#endif
	EMISSION = glow;
}
