shader_type spatial;
render_mode unshaded;

// One flat colour, like a sign. Only the rims are a little darker, so an arm
// still shows in front of the body.

uniform vec3 color : source_color = vec3(1.0);
uniform float rim = 0.68;

void fragment() {
	float facing = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	ALBEDO = color * mix(rim, 1.0, smoothstep(0.1, 0.6, facing));
}
