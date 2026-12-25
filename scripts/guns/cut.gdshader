shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;

// What a blade leaves in the air: a white hot line on the outside, and a glow next to it
// that breaks up into strands. The sheet goes along the cut, and from the outside to the
// inside. How fresh it is there comes with the corners.

uniform vec3 color : source_color = vec3(1.0);
// As in gun_model.gdshader.
instance uniform float close_up = 0.0;

const float LINE = 0.16;

void vertex() {
	POSITION = PROJECTION_MATRIX * (MODELVIEW_MATRIX * vec4(VERTEX, 1.0));
	if (close_up > 0.0) {
		POSITION.xy *= close_up;
		POSITION.z = mix(POSITION.w, POSITION.z, 0.05);
	}
}

void fragment() {
	float fresh = COLOR.a;
	float across = UV.y;
	float strand = fract(sin(floor(across * 13.0) * 12.9898) * 43758.5453);
	float glow = smoothstep(0.0, LINE, across) * (1.0 - smoothstep(LINE, 1.0, across));
	glow *= smoothstep(strand * 0.55, strand * 0.55 + 0.35, fresh);
	float line = (1.0 - smoothstep(0.0, 0.09, abs(across - LINE))) * smoothstep(0.15, 0.6, fresh);
	ALBEDO = mix(color, vec3(1.0), line * line * smoothstep(0.35, 0.9, fresh));
	ALPHA = max(glow * 0.85, line);
}
