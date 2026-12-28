shader_type spatial;

// Many blocks in one mesh. Each corner knows the colour of its block, how far it is to an
// edge that can be boosted off, and where on its face it is, which is all that the lines
// of a pattern need.

#include "res://scripts/descent/great_eye.gdshaderinc"

uniform vec3 trim : source_color = vec3(1.0);
uniform float trim_width = 0.09;
// Something below that shines up through the gaps of the ground: where its middle is, how far it
// reaches to its sides, in metres, less than 0 if it lies across, and how bright it is. Then where it
// looks, how far it is open, and how much of the ground above it is gone. See Beneath.
global uniform vec4 beneath;
global uniform vec4 beneath_eye;

const vec3 EYE_COLOR = vec3(0.48, 0.79, 0.68);
// So many metres it seems to lie below the ground, and so wide the gaps are that it shines through.
const float EYE_DEEP = 2.4;
const float GAP = 0.02;
// Cracks in one metre.
const float CRACKS = 0.55;

const int TILES = 1;
const int BEAMS = 2;
const int BOARDS = 3;
const int SLABS = 4;
const int WAVES = 5;
const int STRIPES = 6;
const int GRID = 7;

varying flat vec3 paint;
varying flat vec3 accent;
varying flat float glow;
varying flat vec2 measure; // metres between two lines, and the height of the face
varying vec3 spot;

vec3 to_linear(vec3 color) {
	return mix(pow((color + vec3(0.055)) / 1.055, vec3(2.4)), color / 12.92, lessThan(color, vec3(0.04045)));
}

void vertex() {
	paint = to_linear(COLOR.rgb);
	accent = to_linear(CUSTOM0.rgb);
	glow = CUSTOM0.a;
	measure = CUSTOM1.xy;
	spot = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

// 1 where distance is below width, with a soft edge one pixel wide. Lines thinner than a
// pixel get fainter instead of flickering.
float strip(float distance, float width) {
	float pixel = max(fwidth(distance), 1e-5);
	return (1.0 - smoothstep(width - pixel, width + pixel, distance)) * min(2.0 * width / pixel, 1.0);
}

// The same for lines that repeat. The pixel is measured where nothing jumps.
float lines(float place, float spacing, float width) {
	float pixel = max(fwidth(place), 1e-5);
	float distance = abs(place - round(place / spacing) * spacing);
	return (1.0 - smoothstep(width - pixel, width + pixel, distance)) * min(2.0 * width / pixel, 1.0);
}

// How far it is to the closest crack, in cells. The ground has broken around points that lie about
// anyhow, so the cracks run straight, meet, and are wide in some places and closed in others.
float cracks(vec2 at) {
	at += 0.22 * vec2(patches(at * 3.1), patches(at * 3.1 + 17.0));
	vec2 cell = floor(at);
	vec2 near = vec2(8.0);
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 there = cell + vec2(float(x), float(y));
			vec2 to = there + fract(sin(vec2(dot(there, vec2(127.1, 311.7)), dot(there, vec2(269.5, 183.3)))) * 43758.5) - at;
			float far = dot(to, to);
			near = far < near.x ? vec2(far, near.x) : vec2(near.x, min(near.y, far));
		}
	}
	return sqrt(near.y) - sqrt(near.x);
}

// All gaps of the ground, a bit wider than the lines that show them, and cracks that nobody sees
// before something shines through them. Not all of them are open.
float gaps(int pattern, vec2 at) {
	float gap = 0.0;
	if (pattern == GRID) {
		gap = max(lines(at.x, measure.x, GAP), lines(at.y, measure.x, GAP));
	} else if (pattern == SLABS) {
		float row = floor(at.y / measure.x + 0.5);
		gap = max(lines(at.y, measure.x, GAP), lines(at.x + mod(row, 2.0) * measure.x * 0.5, measure.x, GAP));
	} else {
		gap = lines(at.x, measure.x, GAP);
	}
	float open = patches(spot.xz * 0.9 + 7.0);
	float crack = strip(cracks(spot.xz * CRACKS), 0.034 * smoothstep(0.3, 0.75, patches(spot.xz * 0.7 + 31.0)));
	return max(gap * smoothstep(0.35, 0.7, open), crack);
}

// What shines up from below, and how much of the ground is not there any more. Whoever moves sees
// that it is further down than the ground.
vec4 shine_from_below(vec3 camera, float gap) {
	vec2 at = spot.xz + (spot.xz - camera.xz) * EYE_DEEP / max(camera.y - spot.y, 0.4) - beneath.xy;
	at /= abs(beneath.z);
	at = beneath.z < 0.0 ? vec2(at.y, -at.x) : at;
	vec2 eye = great_eye(at, beneath_eye.xy, beneath_eye.z);
	float around = 0.6 * exp(-dot(at, at) * 5.0);
	float gone = eye.y * beneath_eye.w;
	return vec4(EYE_COLOR * beneath.w * (eye.x * max(gap, gone) + around * gap * (1.0 - eye.y)), gone);
}

void fragment() {
	int pattern = int(UV2.y + 0.5);
	float line = 0.0;
	if (pattern == TILES) {
		line = lines(UV.x, measure.x, 0.05);
	} else if (pattern == BEAMS) {
		line = lines(UV.x, measure.x, 0.1);
		line = max(line, strip(UV.y, 0.24));
		line = max(line, strip(measure.y - UV.y, 0.2));
	} else if (pattern == BOARDS) {
		line = lines(UV.x, measure.x, 0.03);
	} else if (pattern == SLABS) {
		line = lines(UV.y, measure.x, 0.025);
		// Every other row is shifted by half a slab.
		float row = floor(UV.y / measure.x + 0.5);
		line = max(line, lines(UV.x + mod(row, 2.0) * measure.x * 0.5, measure.x, 0.025));
	} else if (pattern == WAVES) {
		// Short bright strokes that drift along.
		float row = floor(UV.x / measure.x + 0.5);
		float drift = UV.y + sin(row * 12.9) * 7.0 + TIME * 0.5;
		float bend = 0.18 * sin(UV.y * 1.3 + TIME * 0.6 + row);
		line = lines(UV.x + bend, measure.x, 0.045) * smoothstep(0.35, 0.6, sin(drift * 1.1));
	} else if (pattern == STRIPES) {
		// As broad as what is left between them.
		line = lines(UV.x, measure.x, measure.x * 0.25);
	} else if (pattern == GRID) {
		line = max(lines(UV.x, measure.x, 0.012), lines(UV.y, measure.x, 0.012));
	}
	ALBEDO = mix(paint, accent, line);
	ALBEDO = mix(ALBEDO, trim, strip(UV2.x, trim_width));
	EMISSION = paint * glow * (1.0 - line);
	if (beneath.w > 0.0 && pattern > 0 && measure.y == 0.0 && spot.y < 0.05) {
		vec4 below = shine_from_below(CAMERA_POSITION_WORLD, gaps(pattern, UV));
		ALBEDO *= 1.0 - below.a;
		EMISSION += below.rgb;
	}
	ROUGHNESS = 0.9;
	SPECULAR = 0.2;
}
