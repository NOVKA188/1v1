// What a hit does to the figure of whoever it killed. The skin and the line around it are
// both drawn with this, so a hole goes through both of them.

const int MOST_HOLES = 8;

// The first few numbers of an instance belong to the paint. These three tell where a point
// of the part was when they were hit, from the middle of the body. What the hit did there
// stays on the part, wherever it goes.
instance uniform vec4 was_x : instance_index(4) = vec4(1.0, 0.0, 0.0, 0.0);
instance uniform vec4 was_y : instance_index(5) = vec4(0.0, 1.0, 0.0, 0.0);
instance uniform vec4 was_z : instance_index(6) = vec4(0.0, 0.0, 1.0, 0.0);
// Two ways to measure how far along the part something is, and what is left of it: from the
// first to the second number of the one, and from the third to the last of the other.
instance uniform vec4 way_along : instance_index(7) = vec4(0.0, 1.0, 0.0, 0.0);
instance uniform vec4 way_across : instance_index(8) = vec4(1.0, 0.0, 0.0, 0.0);
instance uniform vec4 limits : instance_index(9) = vec4(-1000.0, 1000.0, -1000.0, 1000.0);

// How much a cut bends, and how ragged it is.
uniform float bend = 0.0;
uniform float ragged = 0.0;
// Holes right through the body: where, and how wide. All of them go the same way. Slim
// ones are that many times as long as they are wide.
uniform vec4 holes[MOST_HOLES];
uniform vec3 shot = vec3(0.0, 0.0, -1.0);
uniform float slim = 1.0;
// From here on it burns away, up to that far.
uniform vec3 burns_from = vec3(0.0);
uniform float burnt = 0.0;
// How much of it has melted, from 0 to 1, and the floor it sinks into: the way up from it,
// and how high it is.
uniform float melted = 0.0;
uniform vec4 ground = vec4(0.0, 1.0, 0.0, -1000.0);
// Where the middle of the body is on that floor.
uniform vec3 stands_at = vec3(0.0);

const float HEIGHT = 1.85;

float chance(vec3 p) {
	return fract(sin(dot(p, vec3(12.9898, 78.233, 37.719))) * 43758.5453);
}

// Smooth hills and valleys between 0 and 1, a metre apart.
float hills(vec3 p) {
	vec3 corner = floor(p);
	vec3 share = p - corner;
	share = share * share * (3.0 - 2.0 * share);
	vec2 one = vec2(0.0, 1.0);
	float near = mix(mix(chance(corner), chance(corner + one.yxx), share.x),
			mix(chance(corner + one.xyx), chance(corner + one.yyx), share.x), share.y);
	float far = mix(mix(chance(corner + one.xxy), chance(corner + one.yxy), share.x),
			mix(chance(corner + one.xyy), chance(corner + one.yyy), share.x), share.y);
	return mix(near, far, share.z);
}

vec3 place_then(vec3 p) {
	vec4 here = vec4(p, 1.0);
	return vec3(dot(was_x, here), dot(was_y, here), dot(was_z, here));
}

// It sinks into the floor and gets wide at the bottom. What sticks out sags first.
vec3 melt(vec3 world, vec3 was) {
	if (melted <= 0.0) {
		return world;
	}
	float high = dot(world, ground.xyz) - ground.w;
	vec3 beside = world - stands_at;
	beside -= ground.xyz * dot(beside, ground.xyz);
	float sag = melted * (0.5 * smoothstep(0.15, 0.6, length(beside)) + (hills(was * 6.0) - 0.3) * 0.4);
	float now = high - pow(melted, 1.6) * HEIGHT - sag * smoothstep(0.0, 0.5, high);
	float foot = melted * 1.4 * exp(-max(now, 0.0) * 5.0);
	return world + ground.xyz * (now - high) + beside * foot;
}

// Most of a part may be on the other side of a cut. That is pushed together right behind
// it, along the part, so that hardly any of it has to be drawn. What is left stays as it is.
vec3 push_together(vec3 p) {
	float room = 0.06 + ragged * 0.5 + bend * 0.1;
	if (abs(way_along.y) > 0.3) {
		float far = dot(way_along, vec4(p, 1.0));
		float across = dot(way_across, vec4(p, 1.0));
		far += bend * across * across;
		p.y += (clamp(far, limits.x - room, limits.y + room) - far) / way_along.y;
	}
	if (abs(way_across.x) > 0.3) {
		float far = dot(way_across, vec4(p, 1.0));
		p.x += (clamp(far, limits.z - room, limits.w + room) - far) / way_across.x;
	}
	return p;
}

vec2 measure(vec3 p) {
	vec4 here = vec4(p, 1.0);
	return vec2(dot(way_along, here), dot(way_across, here));
}

// Metres to the nearest cut. Below zero it is on the other side of it.
float to_cut(vec2 how_far, vec3 was) {
	float bent = how_far.x + bend * how_far.y * how_far.y;
	if (ragged > 0.0) {
		bent += (hills(was * 23.0) - 0.5) * ragged;
	}
	return min(min(bent - limits.x, limits.y - bent), min(how_far.y - limits.z, limits.w - how_far.y));
}

// The same for the nearest hole.
float to_hole(vec3 was) {
	float nearest = 1000.0;
	if (holes[0].w <= 0.0) {
		return nearest;
	}
	vec3 side = normalize(cross(shot, vec3(0.01, 1.0, 0.02)));
	vec3 up = cross(side, shot);
	for (int i = 0; i < MOST_HOLES; i++) {
		if (holes[i].w > 0.0) {
			vec3 beside = was - holes[i].xyz;
			vec2 off = vec2(dot(beside, side), dot(beside, up));
			if (slim > 1.0) {
				float turn = float(i) * 2.4;
				off = vec2(dot(off, vec2(cos(turn), sin(turn))), dot(off, vec2(-sin(turn), cos(turn))));
				nearest = min(nearest, abs(off.x) + abs(off.y) / slim - holes[i].w);
			} else {
				nearest = min(nearest, length(off) - holes[i].w);
			}
		}
	}
	return nearest;
}

// And for whatever has burnt away.
float to_fire(vec3 was) {
	if (burnt <= 0.0) {
		return 1000.0;
	}
	return length(was - burns_from) + (hills(was * 9.0) - 0.5) * 0.35 + (hills(was * 31.0) - 0.5) * 0.12 - burnt;
}
