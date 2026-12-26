shader_type canvas_item;
// Round window of the minimap: soft edge, inner shadow and a night tint.

uniform float night : hint_range(0.0, 1.0) = 0.0;
uniform float edge_px = 1.5;

void fragment() {
	vec2 from_center = UV * 2.0 - 1.0;
	float radius = length(from_center);
	float soft = fwidth(radius) * edge_px;
	vec4 map = texture(TEXTURE, UV);
	float shade = mix(1.0, 0.62, smoothstep(0.72, 1.0, radius));
	vec3 night_tint = map.rgb * vec3(0.5, 0.58, 0.72);
	map.rgb = mix(map.rgb, night_tint, night) * shade;
	COLOR = vec4(map.rgb, 1.0 - smoothstep(1.0 - soft, 1.0, radius));
}
