shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled, skip_vertex_transform;

// The beam of the rail gun: a white-hot core, a coloured shell, and two threads wound
// around them that widen, break and go out piece by piece. All of it is painted on one
// flat strip that always turns towards the camera.

uniform vec3 color : source_color = vec3(0.77, 0.48, 1.0);
// From the barrel to where it went, in metres.
uniform vec3 way = vec3(0.0, 0.0, -1.0);
// Seconds since the shot.
uniform float age = 0.0;

// Half as wide as the strip.
const float HALF = 0.5;
const float CORE = 0.05;
const float CORE_SECONDS = 0.15;
const float SHELL = 0.12;
const float SHELL_SECONDS = 0.34;
const float THREAD = 0.021;
const float THREAD_SECONDS = 0.75;
// Threads break after this time. Around the barrel they go first, so that what is left
// says less about where the shooter is.
const float WHOLE_SECONDS = 0.1;
const float SOONER = 0.45;
// Radians for each metre.
const float TWIST = 2.6;
// Closer to the camera than the first there is nothing, from the second on all of it.
const vec2 NEAR = vec2(0.7, 2.6);

varying float along;
varying float across;

void vertex() {
	vec3 spot = MODEL_MATRIX[3].xyz + way * UV.x - CAMERA_POSITION_WORLD;
	along = UV.x * length(way);
	across = (UV.y * 2.0 - 1.0) * HALF;
	spot += normalize(cross(way, spot) + vec3(0.0, 0.0001, 0.0)) * across;
	VERTEX = mat3(VIEW_MATRIX) * spot;
}

float chance(float number) {
	return fract(sin(number * 91.345) * 47453.545);
}

// 1 on a line this thick, with an edge as soft as one pixel. It never gets thinner than that.
float on_line(float off, float thick, float pixel) {
	return 1.0 - smoothstep(0.0, pixel, abs(off) - max(thick, pixel * 0.5));
}

void fragment() {
	float pixel = max(fwidth(across), 0.0004);
	vec3 paint = color;
	float cover = 0.0;

	float left = 1.0 - age / SHELL_SECONDS;
	if (left > 0.0) {
		cover = on_line(across, SHELL * left, pixel) * 0.75 * left;
	}

	float opened = 1.0 - pow(1.0 - min(age / THREAD_SECONDS, 1.0), 3.0);
	float reach = mix(0.07, 0.36, opened);
	float broken = (age - WHOLE_SECONDS) / (THREAD_SECONDS - WHOLE_SECONDS) + SOONER * (1.0 - along / length(way));
	for (float i = 0.0; i < 2.0; i++) {
		float turn = along * TWIST - age * 4.0 + i * PI;
		float slope = reach * TWIST * cos(turn);
		float off = (across - reach * sin(turn)) / sqrt(1.0 + slope * slope);
		float whole = step(broken, chance(floor(turn * 1.9) + i * 37.0) * (1.0 - SOONER) + SOONER);
		float thread = on_line(off, THREAD * (1.0 - age / THREAD_SECONDS), pixel) * whole;
		// The half of each turn that is in front looks lighter.
		paint = mix(paint, mix(color * 0.75, mix(color, vec3(1.0), 0.6), step(0.0, slope)), thread);
		cover = max(cover, thread * 0.9);
	}

	left = 1.0 - age / CORE_SECONDS;
	if (left > 0.0) {
		float core = on_line(across, CORE * sqrt(left), pixel);
		paint = mix(paint, vec3(1.0), core);
		cover = max(cover, core);
	}

	ALBEDO = paint;
	ALPHA = cover * smoothstep(NEAR.x, NEAR.y, length(VERTEX));
}
