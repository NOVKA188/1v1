shader_type spatial;
render_mode unshaded, shadows_disabled, cull_disabled;

// Arrows on the ground. Light runs along them, the way that somebody has to go. See WayOut.

uniform vec3 color : source_color = vec3(0.24, 0.88, 0.54);
// Rooms of the way out that are gone, and the arrows in them with them.
uniform float gone = 0.0;

varying float metres;

void vertex() {
	metres = UV.y;
	if (UV.x < gone) {
		VERTEX = vec3(0.0, -1000.0, 0.0);
	}
}

void fragment() {
	float wave = fract(metres / 10.0 + TIME * 1.3);
	ALBEDO = color * mix(0.22, 1.0, wave * wave * wave);
}
