// An eye as wide as a room. It is drawn in the dark, through the gaps of the ground, and behind the
// wall of the shaft, and it is the same one everywhere. See GreatEye.

const float EYE_IRIS = 0.44;

float eye_noise(float at) {
	float first = floor(at);
	vec2 two = fract(sin(vec2(first, first + 1.0) * 127.1) * 43758.5);
	return mix(two.x, two.y, smoothstep(0.0, 1.0, at - first));
}

// Soft patches, from 0 to 1.
float patches(vec2 at) {
	vec2 first = floor(at);
	vec4 around = first.xyxy + vec4(0.0, 0.0, 1.0, 1.0);
	vec4 four = fract(sin(vec4(dot(around.xy, vec2(127.1, 311.7)), dot(around.zy, vec2(127.1, 311.7)),
			dot(around.xw, vec2(127.1, 311.7)), dot(around.zw, vec2(127.1, 311.7)))) * 43758.5);
	vec2 share = smoothstep(vec2(0.0), vec2(1.0), at - first);
	return mix(mix(four.x, four.y, share.x), mix(four.z, four.w, share.x), share.y);
}

// How bright it is at a place, as a share of half its width, from -1 to 1. It looks somewhere from
// -1 to 1, and its lids are open from 0 to 1. The second number tells what is between its lids.
vec2 great_eye(vec2 at, vec2 looks, float open) {
	// The lids are not even, and they shine a little where they meet.
	float edge = 0.66 * open * (1.0 - at.x * at.x) * (1.0 + 0.06 * sin(at.x * 23.0));
	float inside = smoothstep(0.0, 0.05, edge - abs(at.y - 0.05 * at.x));
	float rim = exp(-abs(edge - abs(at.y - 0.05 * at.x)) * 26.0) * max(1.0 - at.x * at.x, 0.0);
	vec2 from = at - looks * vec2(0.34, 0.16);
	float far = length(from) / EYE_IRIS;
	float turn = atan(from.y, from.x);
	float fibres = 0.45 + 0.55 * eye_noise(turn * 19.0 + 60.0) * eye_noise(turn * 7.0 + 90.0 + far * 2.0);
	fibres *= 0.72 + 0.28 * eye_noise(turn * 67.0 + 220.0 + sin(far * 9.0) * 1.5);
	float iris = smoothstep(1.0, 0.93, far) * fibres * mix(0.55, 1.0, smoothstep(0.25, 0.9, far));
	// Three slits instead of one round hole.
	float slits = 1.0;
	for (int i = -1; i <= 1; i++) {
		vec2 slit = (from - vec2(float(i) * 0.115, 0.0)) / vec2(0.036, 0.27 - 0.07 * abs(float(i)));
		slits *= smoothstep(0.8, 1.15, length(slit));
	}
	float white = 0.07 + 0.09 * eye_noise(turn * 31.0 + 11.0) * smoothstep(0.9, 2.2, far);
	return vec2(inside * (iris * slits + white * smoothstep(0.96, 1.04, far)) + rim * 0.22, inside);
}
