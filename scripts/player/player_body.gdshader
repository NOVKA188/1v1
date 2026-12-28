shader_type spatial;
render_mode unshaded;
// See body_seen_through.gdshader.
stencil_mode write, 1;

// One flat colour, like a sign. Only the rims are a little darker, so an arm
// still shows in front of the body.

#include "res://scripts/paint/paint.gdshaderinc"

uniform vec3 color : source_color = vec3(1.0);
uniform float rim = 0.68;
// 1 right after a hit, then back to 0.
uniform float flash = 0.0;
// See gun_model.gdshader.
global uniform vec4 light_around : source_color;

void vertex() {
	paint_at = paint_place(VERTEX);
	paint_facing = NORMAL;
}

void fragment() {
	float facing = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	ALBEDO = mix(painted(color) * light_around.rgb * mix(rim, 1.0, smoothstep(0.1, 0.6, facing)), vec3(1.0), flash);
}
