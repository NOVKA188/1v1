shader_type spatial;
render_mode unshaded;

// Plain colour with a white border. White rings run outwards over a jump pad, arrows run
// both ways from the middle of a speed tile, and over a launch pad to where it throws you.
// Round ones can also be drums let into the floor.

uniform vec3 color : source_color = vec3(0.5);
uniform vec2 half_size = vec2(1.2);
uniform bool is_round = true;
uniform bool is_drum = false;
// The way it throws you, along x and z. Zero for straight up.
uniform vec2 throws_to = vec2(0.0);
uniform vec3 skin : source_color = vec3(0.94, 0.88, 0.76);
uniform vec3 rim : source_color = vec3(0.36, 0.13, 0.11);
uniform vec3 stud : source_color = vec3(0.93, 0.70, 0.30);
// 1 right after somebody used it, then back to 0.
uniform float flash = 0.0;

const float BORDER = 0.09;
const float EDGE = 0.26;

varying vec3 local;

void vertex() {
	local = VERTEX;
}

// 1 where distance is below width, with a soft edge one pixel wide.
float strip(float distance, float width) {
	float pixel = fwidth(distance);
	return 1.0 - smoothstep(width - pixel, width + pixel, distance);
}

float arrows_to(vec2 way, float reach) {
	float along = dot(local.xz, way);
	float aside = abs(dot(local.xz, vec2(-way.y, way.x)));
	const float GAP = 0.95;
	float place = (fract((along + aside * 0.8 - TIME * 2.4) / GAP) - 0.5) * GAP;
	return strip(abs(place), 0.13) * strip(aside, reach * 0.5) * strip(length(local.xz), reach * 0.86);
}

void fragment() {
	float marked;
	vec3 plain = color;
	if (is_drum) {
		// The colour that tells what it does is painted onto the skin.
		float far = length(local.xz);
		float reach = half_size.x - EDGE;
		float ring = fract(TIME * 0.7);
		marked = strip(abs(far / reach - ring), 0.045) * (1.0 - ring * ring);
		if (throws_to != vec2(0.0)) {
			marked = arrows_to(throws_to, reach);
		}
		plain = mix(mix(skin, color, strip(far, reach * 0.86)), rim, 1.0 - strip(far, reach));
		float studs = round(6.283 * reach / 0.3);
		float around = (fract(atan(local.z, local.x) / 6.283 * studs) - 0.5) * 6.283 * reach / studs;
		plain = mix(plain, stud, strip(length(vec2(around, far - reach - EDGE * 0.5)), 0.07));
	} else if (is_round) {
		float middle = length(local.xz) / half_size.x;
		float ring = fract(TIME * 0.7);
		marked = strip(abs(middle - ring), 0.045) * (1.0 - ring * ring);
		marked = max(marked, strip(middle, 0.22));
		marked = max(marked, strip((1.0 - middle) * half_size.x, BORDER));
	} else {
		vec2 inside = half_size - abs(local.xz);
		// Lines of equal value are arrow heads that point away from the middle.
		float along = abs(local.x) + abs(local.z) * 0.7;
		float gap = 0.62;
		float place = (fract((along - TIME * 1.6) / gap) - 0.5) * gap;
		float arrows = 1.0 - smoothstep(0.08, 0.1, abs(place));
		arrows *= 1.0 - smoothstep(0.55, 0.6, abs(local.z) / half_size.y);
		arrows *= smoothstep(0.0, 0.5, abs(local.x) - 0.1);
		marked = max(arrows, strip(min(inside.x, inside.y), BORDER));
	}
	ALBEDO = mix(plain, vec3(1.0), clamp(marked + flash * 0.8, 0.0, 1.0));
}
