shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;

// White hot in the middle, and in the colour of the gun towards the tips.

uniform vec3 color : source_color = vec3(1.0);
// See gun_model.gdshader.
instance uniform float close_up = 0.0;

void vertex() {
	POSITION = PROJECTION_MATRIX * (MODELVIEW_MATRIX * vec4(VERTEX, 1.0));
	if (close_up > 0.0) {
		POSITION.xy *= close_up;
		POSITION.z = mix(POSITION.w, POSITION.z, 0.05);
	}
}

void fragment() {
	ALBEDO = mix(color, vec3(1.0), smoothstep(0.35, 0.8, COLOR.a));
	ALPHA = smoothstep(0.0, 0.45, COLOR.a);
}
