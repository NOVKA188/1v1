shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;

// The trail of a blade. How solid it is comes with the corners.

uniform vec3 color : source_color = vec3(1.0);
// As in gun_model.gdshader.
instance uniform float close_up = 0.0;

void vertex() {
	POSITION = PROJECTION_MATRIX * (MODELVIEW_MATRIX * vec4(VERTEX, 1.0));
	if (close_up > 0.0) {
		POSITION.xy *= close_up;
		POSITION.z = mix(POSITION.w, POSITION.z, 0.05);
	}
}

void fragment() {
	ALBEDO = color;
	ALPHA = COLOR.a;
}
