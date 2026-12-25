shader_type canvas_item;

// A colour that is strong at the edges of the screen, and only a hint of itself in the
// middle, where you have to see what you aim at.

uniform float middle : hint_range(0.0, 1.0) = 0.13;

void fragment() {
	// 0 in the middle, 1 at each edge, and more in the corners.
	float away = length(UV - 0.5) * 2.0;
	COLOR.a *= mix(middle, 1.0, smoothstep(0.35, 1.3, away));
}
