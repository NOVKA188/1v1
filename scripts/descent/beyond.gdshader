shader_type spatial;
render_mode unshaded, fog_disabled, shadows_disabled;

// What there is where the wall of the shaft ends. It is only a flat window, but whoever looks through
// it sees something that is as round as a hill, some metres away. See Beyond.

#include "res://scripts/descent/great_eye.gdshaderinc"

uniform vec3 color : source_color = vec3(0.72, 0.9, 0.84);
// Where the middle of its eye is, how far that is open, and where it looks.
uniform vec3 place = vec3(0.0, 0.0, -9.0);
uniform float open = 1.0;
uniform vec2 looks = vec2(0.0);
// How bright it is in the elevator, and how bright the light is that you carry.
uniform float lamp = 1.0;
uniform float torch = 1.0;

const float ROUND = 60.0;
const float REACH = 13.0;
const vec3 SKIN = vec3(0.15, 0.17, 0.155);

varying vec3 spot;

void vertex() {
	spot = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 ray = normalize(spot - CAMERA_POSITION_WORLD);
	vec3 from = CAMERA_POSITION_WORLD - place + vec3(0.0, 0.0, ROUND);
	float along = dot(from, ray);
	float far = -along - sqrt(max(along * along - dot(from, from) + ROUND * ROUND, 0.0));
	vec2 at = (from + ray * far).xy / REACH;
	vec2 eye = great_eye(at, looks, open);
	// Its folds go around its lids, and further away they are as thick as you are tall.
	float away = abs(at.y - 0.05 * at.x) - 0.66 * open * max(1.0 - at.x * at.x, 0.0);
	float wave = 8.0 * sqrt(max(away, 0.0) + 0.02) + 1.5 * patches(at * vec2(1.6, 2.6)) + 0.4 * patches(at * 9.0);
	float fold = abs(fract(wave) - 0.5) * 2.0;
	float skin = (0.25 + 0.75 * smoothstep(0.0, 0.5, fold)) * (0.7 + 0.3 * fold) * (0.75 + 0.5 * patches(at * vec2(34.0, 21.0)));
	float cone = smoothstep(0.86, 0.97, dot(ray, CAMERA_DIRECTION_WORLD));
	float light = lamp * 1.1 / (1.0 + far * far * 0.018) + torch * cone * 2.4 / (1.0 + far * far * 0.03);
	vec3 glow = color * eye.y * eye.x + color * 0.3 * open * exp(-max(away, 0.0) * 9.0) * skin * (1.0 - eye.y);
	ALBEDO = SKIN * skin * light * (1.0 - eye.y) + glow + color * eye.x * (1.0 - eye.y) * 0.4;
}
