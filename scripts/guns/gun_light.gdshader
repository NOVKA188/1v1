shader_type spatial;
render_mode unshaded, depth_draw_never, shadows_disabled;

// A light on a gun, white in the middle and coloured towards its rim. A soft one also
// fades away there, so it hangs in the air like a glow.

uniform vec3 color : source_color = vec3(1.0);
uniform bool soft = false;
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
	float facing = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	ALBEDO = mix(color, vec3(1.0), soft ? pow(facing, 12.0) : pow(facing, 3.0) * 0.8);
	ALPHA = soft ? pow(facing, 3.0) * 0.9 : 1.0;
}
