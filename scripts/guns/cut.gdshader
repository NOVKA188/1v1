shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;

// What a blade leaves in the air: a white hot line where its tip was, and a glow around it
// that breaks up into strands. The sheet goes along the cut, and away from the line to its
// inside, or below 0 to its outside. How fresh it is there comes with the corners.

uniform vec3 color : source_color = vec3(1.0);
// As in gun_model.gdshader.
instance uniform float close_up = 0.0;

const float INSIDE = 0.8;
const float OUTSIDE = 0.2;
const float LINE = 0.07;

void vertex() {
	POSITION = PROJECTION_MATRIX * (MODELVIEW_MATRIX * vec4(VERTEX, 1.0));
	if (close_up > 0.0) {
		POSITION.xy *= close_up;
		POSITION.z = mix(POSITION.w, POSITION.z, 0.05);
	}
}

void fragment() {
	float fresh = COLOR.a;
	float away = UV.y > 0.0 ? UV.y / INSIDE : -UV.y / OUTSIDE;
	float strand = fract(sin(floor(UV.y * 17.0) * 12.9898) * 43758.5453);
	float glow = 1.0 - smoothstep(0.35, 1.0, away);
	glow *= smoothstep(strand * 0.6, strand * 0.6 + 0.3, fresh);
	float line = (1.0 - smoothstep(0.0, LINE, abs(UV.y))) * smoothstep(0.15, 0.6, fresh);
	ALBEDO = mix(color, vec3(1.0), line * smoothstep(0.35, 0.9, fresh));
	ALPHA = max(glow * 0.95, line);
}
