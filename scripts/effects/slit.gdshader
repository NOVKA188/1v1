shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled, skip_vertex_transform;

// What hangs in the air where a blade went right through somebody, or behind whoever cut
// through it themselves: a white-hot line with a glow around it, pointed at both ends. It
// opens at once, from where the blade came in, and closes slowly. Like the beam of the rail
// gun, it is one flat strip that always turns towards the camera.

uniform vec3 color : source_color = vec3(1.0, 0.2, 0.27);
// From one end to the other, in metres.
uniform vec3 way = vec3(1.0, 0.0, 0.0);
// Half as wide as the glow is at first.
uniform float width = 0.1;
// How much of its time is over, from 0 to 1.
uniform float age = 0.0;
// At 1 it is thickest in the middle, and the higher this is, the closer to its far end.
uniform float lean = 1.0;

// It is open after this share of its time, and starts to close after that one.
const float OPENS = 0.1;
const float CLOSES = 0.3;
// The white line is this much thinner than the glow.
const float LINE = 0.25;

varying float along;
varying float across;

void vertex() {
	vec3 spot = MODEL_MATRIX[3].xyz + way * (UV.x - 0.5) - CAMERA_POSITION_WORLD;
	along = UV.x;
	across = UV.y * 2.0 - 1.0;
	spot += normalize(cross(way, spot) + vec3(0.0, 0.0001, 0.0)) * across * width;
	VERTEX = mat3(VIEW_MATRIX) * spot;
}

void fragment() {
	float pixel = max(fwidth(across), 0.0001);
	float closing = 1.0 - smoothstep(CLOSES, 1.0, age);
	float thick = sin(PI * pow(along, lean)) * closing;
	float line = 1.0 - smoothstep(0.0, pixel, abs(across) - max(thick * LINE, pixel * 0.5));
	float glow = 1.0 - smoothstep(thick * LINE, max(thick, 0.0001), abs(across));
	ALBEDO = mix(color, vec3(1.0), line);
	ALPHA = max(line * step(0.02, thick), glow * 0.8) * step(along, age / OPENS);
}
