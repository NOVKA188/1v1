shader_type spatial;
render_mode unshaded;

// A dark disc with a white ring that fills up clockwise.

uniform float radius = 0.5;
// From 0 to 1.
instance uniform float filled = 1.0;

const vec3 DARK = vec3(0.045, 0.056, 0.09);

varying vec3 local;

void vertex() {
	local = VERTEX;
}

void fragment() {
	float out_there = length(local.xz) / radius;
	float turned = fract(atan(local.x, -local.z) / TAU);
	float soft = fwidth(out_there);
	float ring = smoothstep(0.7 - soft, 0.7 + soft, out_there);
	ALBEDO = mix(DARK, vec3(1.0), ring * step(turned, filled));
}
