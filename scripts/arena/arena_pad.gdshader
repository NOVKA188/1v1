shader_type spatial;
render_mode unshaded;

// Plain colour with a white border. White rings run outwards over a jump pad,
// and arrows run both ways from the middle of a speed tile.

uniform vec3 color : source_color = vec3(0.5);
uniform vec2 half_size = vec2(1.2);
uniform bool is_round = true;
// 1 right after somebody used it, then back to 0.
uniform float flash = 0.0;

const float BORDER = 0.09;

varying vec3 local;

void vertex() {
	local = VERTEX;
}

// 1 where distance is below width, with a soft edge one pixel wide.
float strip(float distance, float width) {
	float pixel = fwidth(distance);
	return 1.0 - smoothstep(width - pixel, width + pixel, distance);
}

void fragment() {
	float marked;
	if (is_round) {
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
	ALBEDO = mix(color, vec3(1.0), clamp(marked + flash * 0.8, 0.0, 1.0));
}
