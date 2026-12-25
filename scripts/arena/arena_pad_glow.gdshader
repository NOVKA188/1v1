shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;

// The faint column of light over a jump pad or lava, so it can be seen from afar.

uniform vec3 color : source_color = vec3(0.5);
uniform float height = 1.6;
uniform float strength = 0.4;
uniform float flash = 0.0;

varying float share;

void vertex() {
	share = VERTEX.y / height + 0.5;
}

void fragment() {
	ALBEDO = mix(color, vec3(1.0), flash * 0.5);
	ALPHA = (1.0 - share) * (1.0 - share) * (strength + flash * 0.5);
}
