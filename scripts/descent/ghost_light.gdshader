shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

// Light in the air, brightest where most of it is behind each other. See GhostLight.

uniform vec3 color : source_color = vec3(1.0, 0.88, 0.6);
instance uniform float power = 1.0;
// A ring on the floor gets fainter towards its upper rim.
instance uniform float fades_up = 0.0;

varying float up;

void vertex() {
	up = VERTEX.y + 0.5;
}

void fragment() {
	float facing = abs(dot(normalize(NORMAL), VIEW));
	float middle = mix(pow(facing, 1.5) * 0.9 + 0.1, (1.0 - up) * (1.0 - up), fades_up);
	ALBEDO = color * power * middle;
}
