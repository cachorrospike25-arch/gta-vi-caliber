shader_type canvas_item;
// Ribbon whose width is set in world metres but never falls under a number of
// screen pixels, so roads and routes stay readable at every map zoom.
// Vertices sit on the centre line; UV carries normal * half width (metres).

uniform float zoom = 1.0;
uniform float min_px = 1.4;
uniform float grow_px = 0.0;
uniform vec4 tint : source_color = vec4(1.0);
uniform float tint_mix : hint_range(0.0, 1.0) = 0.0;
uniform float opacity : hint_range(0.0, 1.0) = 1.0;

void vertex() {
	float half_width = max(length(UV), 0.001);
	float wanted = max(half_width, min_px * 0.5 / zoom) + grow_px / zoom;
	VERTEX += UV / half_width * wanted;
	COLOR = mix(COLOR, tint, tint_mix);
	COLOR.a *= opacity;
}

void fragment() {
	COLOR = COLOR;
}
