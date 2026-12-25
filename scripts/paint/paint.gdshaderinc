// What somebody painted on a model. PaintSheet tells how the parts lie on the sheet, and this
// finds the texel for a pixel in the same way.

// For each texel the number of its colour, or 0 where the model keeps its own.
uniform sampler2D paint : filter_nearest, repeat_disable;
uniform sampler2D paint_colors : source_color, filter_nearest, repeat_disable;
uniform bool is_painted = false;
// Where the part begins, and its size with its longest axis, seen from itself.
instance uniform vec3 paint_from = vec3(0.0);
instance uniform vec4 paint_size = vec4(1.0, 1.0, 1.0, 0.0);
// Texels along each axis.
instance uniform vec3 paint_count = vec3(1.0);
// Where it begins on the sheet.
instance uniform vec2 paint_corner = vec2(0.0);

// Picked by a number, since not every driver likes that with the parts of a vector.
const vec3 PAINT_AXES[3] = { vec3(1.0, 0.0, 0.0), vec3(0.0, 1.0, 0.0), vec3(0.0, 0.0, 1.0) };
// A few places within each pixel, so nothing flickers far away.
const vec2 PAINT_TAPS[4] = { vec2(-0.125, -0.375), vec2(0.375, -0.125), vec2(0.125, 0.375), vec2(-0.375, 0.125) };

// Where the pixel is within the part, from 0 to 1 along each axis, and which way its
// surface faces, both seen from the part itself. vertex() has to set them.
varying vec3 paint_at;
varying vec3 paint_facing;

vec3 paint_place(vec3 at) {
	return (at - paint_from) / paint_size.xyz;
}

int paint_number(vec2 corner, vec2 count, vec2 texel) {
	return int(texelFetch(paint, ivec2(corner + clamp(texel, vec2(0.0), count - 1.0)), 0).r * 255.0 + 0.5);
}

vec3 paint_color(int number, vec3 plain) {
	return number == 0 ? plain : texelFetch(paint_colors, ivec2(number, 0), 0).rgb;
}

// How much each of three texels in a row has to say, by the distance from the middle one.
vec3 paint_votes(float away) {
	return vec3(0.5 * (0.5 - away) * (0.5 - away), 0.75 - away * away, 0.5 * (0.5 + away) * (0.5 + away));
}

// Close up, the nine texels around the pixel vote for its colour. That makes smooth lines
// of the steps at the edges of a stroke. Only at a line itself, the best two are mixed.
vec3 paint_near(vec2 at, float pixel, vec2 corner, vec2 count, vec3 plain) {
	vec2 middle = floor(at);
	vec3 by_x = paint_votes(at.x - middle.x - 0.5);
	vec3 by_y = paint_votes(at.y - middle.y - 0.5);
	float votes_across[3] = { by_x.x, by_x.y, by_x.z };
	float votes_down[3] = { by_y.x, by_y.y, by_y.z };
	int numbers[9];
	float votes[9];
	for (int i = 0; i < 9; i++) {
		numbers[i] = paint_number(corner, count, middle + vec2(float(i % 3), float(i / 3)) - 1.0);
		votes[i] = votes_across[i % 3] * votes_down[i / 3];
	}
	int best = -1;
	int next = -1;
	float best_votes = 0.0;
	float next_votes = 0.0;
	for (int i = 0; i < 9; i++) {
		if (numbers[i] == best || numbers[i] == next) {
			continue;
		}
		float all = 0.0;
		for (int j = i; j < 9; j++) {
			all += numbers[j] == numbers[i] ? votes[j] : 0.0;
		}
		if (all > best_votes) {
			next = best;
			next_votes = best_votes;
			best = numbers[i];
			best_votes = all;
		} else if (all > next_votes) {
			next = numbers[i];
			next_votes = all;
		}
	}
	vec3 winner = paint_color(best, plain);
	if (next < 0) {
		return winner;
	}
	float lead = clamp((best_votes - next_votes) / (1.5 * pixel), 0.0, 1.0);
	return mix(paint_color(next, plain), winner, 0.5 + 0.5 * lead);
}

// The colour there, if it is plain where nothing was painted.
vec3 painted(vec3 plain) {
	if (!is_painted) {
		return plain;
	}
	vec3 most = abs(paint_facing);
	int facing = most.x >= most.y && most.x >= most.z ? 0 : (most.y >= most.z ? 1 : 2);
	bool is_far_side = dot(paint_facing, PAINT_AXES[facing]) < 0.0;
	int along = int(paint_size.w);
	int second = (along + 1) % 3;
	int third = (along + 2) % 3;
	vec3 across = PAINT_AXES[facing == along ? second : along];
	vec3 down = PAINT_AXES[facing == third ? second : third];
	vec2 count = vec2(dot(paint_count, across), dot(paint_count, down));
	vec2 corner = paint_corner;
	if (facing == along) {
		corner.x += dot(paint_count, PAINT_AXES[along]);
	} else if (facing == second) {
		corner.y += 2.0 * dot(paint_count, PAINT_AXES[second]);
	}
	corner.y += is_far_side ? count.y : 0.0;

	vec2 at = vec2(dot(paint_at, across), dot(paint_at, down)) * count;
	vec3 to_right = dFdx(paint_at);
	vec3 to_below = dFdy(paint_at);
	vec2 right = vec2(dot(to_right, across), dot(to_right, down)) * count;
	vec2 below = vec2(dot(to_below, across), dot(to_below, down)) * count;
	float pixel = max(length(right), length(below));
	if (pixel < 1.0) {
		return paint_near(at, pixel, corner, count, plain);
	}
	vec3 all = vec3(0.0);
	for (int i = 0; i < 4; i++) {
		vec2 tap = floor(at + right * PAINT_TAPS[i].x + below * PAINT_TAPS[i].y);
		all += paint_color(paint_number(corner, count, tap), plain);
	}
	return all * 0.25;
}
