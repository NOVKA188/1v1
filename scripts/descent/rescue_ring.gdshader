shader_type spatial;
render_mode unshaded, shadows_disabled, blend_add, depth_draw_never;

// A faint ring on the floor that fills up clockwise, and shines in the dark.

uniform float radius = 1.0;
uniform vec3 color : source_color = vec3(1.0);
// From 0 to 1.
instance uniform float filled = 0.0;

varying vec3 local;

void vertex() {
	local = VERTEX;
}

void fragment() {
	float out_there = length(local.xz) / radius;
	float turned = fract(atan(local.x, -local.z) / TAU);
	float soft = fwidth(out_there);
	float ring = smoothstep(0.86 - soft, 0.86 + soft, out_there);
	float inside = 0.05 + 0.13 * step(turned, filled);
	ALBEDO = mix(color, vec3(1.0), 0.35) * (ring * mix(0.35, 1.0, step(turned, filled)) + inside * (1.0 - ring));
}
