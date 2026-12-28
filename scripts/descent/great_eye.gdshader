shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

// An eye as wide as a room, far away in the dark. Only what shines of it can be seen, so nobody
// knows what is around it. See GreatEye.

#include "res://scripts/descent/great_eye.gdshaderinc"

uniform vec3 color : source_color = vec3(0.72, 0.9, 0.84);
// How far its lids are apart, from 0 to 1, where it looks, from -1 to 1, and how bright it is.
uniform float open = 1.0;
uniform vec2 looks = vec2(0.0);
uniform float power = 1.0;

void fragment() {
	ALBEDO = color * power * great_eye((UV - 0.5) * vec2(2.0, -2.0), looks, open).x;
}
