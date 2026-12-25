shader_type spatial;
render_mode unshaded, depth_draw_always, shadows_disabled;

// Somebody who is cloaked, and what they hold. It shows what is behind them, a little out
// of place, and a faint light along the rims. In front of something bright, they are a bit
// darker instead. It has no shadow.
//
// It covers everything it is drawn over, with a picture taken before any of it was there. So
// an arm in front of the body does not show twice.

uniform sampler2D behind : hint_screen_texture, repeat_disable, filter_linear;
uniform vec3 color : source_color = vec3(1.0);
// How much of them can be seen.
uniform float clearness = 0.2;

// How far aside it shows things at its rims, in metres.
const float BEND = 0.07;
// How much of the light also lies on the middle.
const float MIDDLE = 0.35;
const vec3 DARK = vec3(0.06, 0.08, 0.16);

void vertex() {
	if (IN_SHADOW_PASS) {
		VERTEX = vec3(0.0);
	}
}

void fragment() {
	float rim = 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float metres = BEND * rim * rim * abs(PROJECTION_MATRIX[1][1]) / max(-VERTEX.z, 0.1) * 0.5;
	vec2 aside = vec2(NORMAL.x * VIEWPORT_SIZE.y / VIEWPORT_SIZE.x, -NORMAL.y) * metres;
	vec3 seen = textureLod(behind, SCREEN_UV - aside, 0.0).rgb;
	float bright = dot(seen, vec3(0.2126, 0.7152, 0.0722));
	vec3 light = mix(color, DARK, smoothstep(0.25, 0.45, bright));
	ALBEDO = mix(seen, light, clearness * mix(MIDDLE, 1.0, rim * rim));
}
