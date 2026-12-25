shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;

// A thin sheet of light between the posts of a gate. Rings run from its rim to the
// middle, and it is clearer in the middle, so that you see that nothing is in the way.

uniform vec3 color : source_color = vec3(0.24, 0.72, 1.0);
uniform vec2 half_size = vec2(1.8, 1.7);
// 1 right after somebody went through, then back to 0.
uniform float flash = 0.0;

varying vec2 place;

void vertex() {
	place = VERTEX.xy;
}

void fragment() {
	vec2 inside = half_size - abs(place);
	float rim = min(inside.x, inside.y);
	// 0 at the rim and 1 in the middle.
	float depth = clamp(rim / min(half_size.x, half_size.y), 0.0, 1.0);
	float wave = fract(depth * 2.2 - TIME * 0.55);
	float pixel = fwidth(depth) * 2.2;
	float ring = 1.0 - smoothstep(0.1 - pixel, 0.1 + pixel, abs(wave - 0.5));
	float edge = 1.0 - smoothstep(0.06, 0.06 + fwidth(rim) * 2.0, rim);
	float bright = max(ring * 0.55 * (1.0 - depth * 0.5), edge);
	ALBEDO = mix(color, vec3(1.0), clamp(bright * 0.6 + flash * 0.85, 0.0, 1.0));
	ALPHA = clamp(mix(0.62, 0.34, depth) + bright * 0.4 + flash * 0.5, 0.0, 0.96);
}
