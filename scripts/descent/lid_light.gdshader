shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

// The light of an eye on the wall across from it. It comes from far away, so nothing of it is sharp, but
// its three slits are in there. See LidEye.

uniform vec3 color : source_color = vec3(0.72, 0.9, 0.84);
// How far its lids are apart, from 0 to 1, how far it looks to its side, from -1 to 1, and how bright it
// is.
uniform float open = 1.0;
uniform float looks = 0.0;
uniform float power = 1.0;

void fragment() {
	vec2 at = UV * vec2(2.0, -2.0) - vec2(1.0, -1.0);
	float lids = open * (1.0 - at.x * at.x) * 0.9;
	float bright = smoothstep(-0.35, 0.55, lids - abs(at.y)) * (1.0 - smoothstep(0.1, 1.0, abs(at.x)));
	float from = at.x - looks * 0.3;
	for (int i = -1; i <= 1; i++) {
		vec2 slit = vec2((from - float(i) * 0.15) / 0.045, at.y / (0.8 - 0.2 * abs(float(i))));
		bright *= 1.0 - 0.85 * exp(-dot(slit, slit));
	}
	ALBEDO = color * power * bright * smoothstep(1.0, 0.7, abs(at.y));
}
