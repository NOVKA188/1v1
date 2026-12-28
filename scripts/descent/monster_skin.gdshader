shader_type spatial;
render_mode diffuse_lambert, specular_disabled;

// A monster: one plain, dark colour that only shows where some light falls on it, and eyes that
// shine by themselves. Each part is a ball that is pulled apart into a tube, see MonsterShape.

uniform vec3 color : source_color = vec3(0.1);
uniform vec3 light : source_color = vec3(1.0, 0.3, 0.1);
// 1 right after a hit, then back to 0.
instance uniform float flash = 0.0;

varying float glow;

void vertex() {
	VERTEX *= mix(INSTANCE_CUSTOM.w, INSTANCE_CUSTOM.x, UV.x);
	VERTEX.y += (UV.x * 2.0 - 1.0) * INSTANCE_CUSTOM.y;
	glow = INSTANCE_CUSTOM.z;
}

void fragment() {
	float facing = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	ALBEDO = mix(color, vec3(0.0), clamp(glow, 0.0, 1.0)) * mix(0.55, 1.0, smoothstep(0.0, 0.7, facing));
	EMISSION = light * glow * mix(0.6, 1.0, facing) + vec3(0.9) * flash;
}
