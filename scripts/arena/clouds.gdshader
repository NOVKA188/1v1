shader_type spatial;
render_mode unshaded, shadows_disabled, depth_draw_never, cull_disabled;

// One layer of the clouds below a cliff, seen from above. Several of them lie on top of
// each other, and whatever falls gets lost in them bit by bit.

uniform vec3 light : source_color = vec3(1.0, 0.93, 0.87);
uniform vec3 shade : source_color = vec3(0.80, 0.69, 0.74);
// 0 for a few shreds, 1 for a closed cover.
uniform float cover = 0.5;
// Metres from one cloud to the next.
uniform float width = 22.0;
uniform vec2 wind = vec2(0.7, -0.4);
// From this far away on they thin out, and this far away they end.
uniform float fades_from = 1000.0;
uniform float ends_at = 1200.0;

varying vec3 spot;

void vertex() {
	spot = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float chance(vec2 cell) {
	return fract(sin(dot(cell, vec2(127.1, 311.7))) * 43758.5453);
}

float smooth_noise(vec2 at) {
	vec2 cell = floor(at);
	vec2 share = fract(at);
	share = share * share * (3.0 - 2.0 * share);
	return mix(mix(chance(cell), chance(cell + vec2(1.0, 0.0)), share.x),
			mix(chance(cell + vec2(0.0, 1.0)), chance(cell + vec2(1.0, 1.0)), share.x), share.y);
}

void fragment() {
	vec2 at = (spot.xz + wind * TIME) / width + spot.y * 3.7;
	float height = smooth_noise(at) * 0.6 + smooth_noise(at * 2.3 + 5.0 - TIME * 0.02) * 0.28
			+ smooth_noise(at * 5.1 + 9.0) * 0.12;
	float thick = smoothstep(1.0 - cover - 0.14, 1.0 - cover + 0.14, height);
	// Plain steps from shade to light, like everything else here.
	float step_width = max(fwidth(height), 0.004);
	float lit = 0.5 * smoothstep(0.46 - step_width, 0.46 + step_width, height)
			+ 0.5 * smoothstep(0.60 - step_width, 0.60 + step_width, height);
	float far = length(spot - CAMERA_POSITION_WORLD);
	ALBEDO = mix(shade, light, mix(lit, 0.6, smoothstep(60.0, 320.0, far)));
	ALPHA = thick * (1.0 - smoothstep(fades_from, ends_at, far));
}
