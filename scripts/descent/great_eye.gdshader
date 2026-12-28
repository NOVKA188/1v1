shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

// An eye as wide as a room, far away in the dark. Only what shines of it can be seen, so nobody
// knows what is around it. See GreatEye.

uniform vec3 color : source_color = vec3(0.72, 0.9, 0.84);
// How far its lids are apart, from 0 to 1, where it looks, from -1 to 1, and how bright it is.
uniform float open = 1.0;
uniform vec2 looks = vec2(0.0);
uniform float power = 1.0;

const float IRIS = 0.44;

float noise(float at) {
	float first = floor(at);
	vec2 two = fract(sin(vec2(first, first + 1.0) * 127.1) * 43758.5);
	return mix(two.x, two.y, smoothstep(0.0, 1.0, at - first));
}

void fragment() {
	vec2 at = (UV - 0.5) * vec2(2.0, -2.0);
	// The lids are not even, and they shine a little where they meet.
	float edge = 0.66 * open * (1.0 - at.x * at.x) * (1.0 + 0.06 * sin(at.x * 23.0));
	float inside = smoothstep(0.0, 0.05, edge - abs(at.y - 0.05 * at.x));
	float rim = exp(-abs(edge - abs(at.y - 0.05 * at.x)) * 26.0) * (1.0 - at.x * at.x);
	vec2 from = at - looks * vec2(0.34, 0.16);
	float far = length(from) / IRIS;
	float turn = atan(from.y, from.x);
	float fibres = 0.45 + 0.55 * noise(turn * 19.0 + 60.0) * noise(turn * 7.0 + 90.0 + far * 2.0);
	float iris = smoothstep(1.0, 0.93, far) * fibres * mix(0.55, 1.0, smoothstep(0.25, 0.9, far));
	// Three slits instead of one round hole.
	float slits = 1.0;
	for (int i = -1; i <= 1; i++) {
		vec2 slit = (from - vec2(float(i) * 0.115, 0.0)) / vec2(0.036, 0.27 - 0.07 * abs(float(i)));
		slits *= smoothstep(0.8, 1.15, length(slit));
	}
	float white = 0.07 + 0.09 * noise(turn * 31.0 + 11.0) * smoothstep(0.9, 2.2, far);
	ALBEDO = color * power * (inside * (iris * slits + white * smoothstep(0.96, 1.04, far)) + rim * 0.22);
}
