shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled, skip_vertex_transform;

// A star far away in the sky: four long points with four short ones in between, in its own
// colour and white inside. It pops up, turns a little and is gone. It always shows its face
// to the camera.

uniform vec3 color : source_color = vec3(0.18, 0.88, 0.65);
// As long as the star is high, in metres.
uniform vec3 way = vec3(0.0, 1.0, 0.0);
// How much of its time is over, from 0 to 1.
uniform float age = 0.0;

// It is biggest after this share of its time.
const float BIGGEST = 0.18;
// So big are the short points and the white inside.
const float SHORT = 0.5;
const float WHITE = 0.55;
const float TURN = 0.5;

float size() {
	return smoothstep(0.0, BIGGEST, age) * (1.0 - smoothstep(BIGGEST, 1.0, age));
}

vec2 turned(vec2 at, float angle) {
	return mat2(vec2(cos(angle), sin(angle)), vec2(-sin(angle), cos(angle))) * at;
}

// How far a place is outside of a star with four points that end 1 away from its middle.
float outside(vec2 at) {
	at = abs(at);
	float along = max(at.x, at.y);
	float left = 1.0 - sqrt(min(along, 1.0));
	return max(min(at.x, at.y) - left * left, along - 1.0);
}

void vertex() {
	vec3 middle = (VIEW_MATRIX * vec4(MODEL_MATRIX[3].xyz, 1.0)).xyz;
	VERTEX = middle + vec3((UV - 0.5) * length(way) * size(), 0.0);
}

void fragment() {
	float pixel = 2.0 * fwidth(UV.x);
	vec2 at = turned(UV * 2.0 - 1.0, age * TURN) * 1.05;
	float all = min(outside(at), outside(turned(at, PI * 0.25) / SHORT) * SHORT);
	ALBEDO = mix(color, vec3(1.0), 1.0 - smoothstep(-pixel, 0.0, outside(at / WHITE) * WHITE));
	ALPHA = 1.0 - smoothstep(-pixel, 0.0, all);
}
