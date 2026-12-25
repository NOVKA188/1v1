shader_type spatial;
render_mode unshaded, cull_disabled, skip_vertex_transform;
// See body_seen_through.gdshader.
stencil_mode write, 1;

// The same skin as in player_body.gdshader, of somebody who was killed.

#include "res://scripts/paint/paint.gdshaderinc"
#include "res://scripts/bodies/dead_body.gdshaderinc"

uniform vec3 color : source_color = vec3(1.0);
uniform float rim = 0.68;
// What shows where something is missing.
uniform vec3 inside : source_color = vec3(0.4);
// That of the weapon. The edges of whatever it did glow this many metres wide.
uniform vec3 glow : source_color = vec3(1.0);
uniform float seam = 0.0;
// How hot all of it is.
uniform float heat = 0.0;
// How much of it is black, and how much that still glows.
uniform float soot = 0.0;
uniform float embers = 0.0;
// How thick the part is, and half as long as the line down its middle.
instance uniform vec2 thickness : instance_index(10) = vec2(1000.0, 0.0);

const vec3 BLACK = vec3(0.018, 0.018, 0.024);

varying vec3 spot;
varying vec3 was;
varying vec3 eye;
varying float high;

void vertex() {
	VERTEX = push_together(VERTEX);
	paint_at = paint_place(VERTEX);
	paint_facing = NORMAL;
	spot = VERTEX;
	was = place_then(VERTEX);
	vec3 off = CAMERA_POSITION_WORLD - MODEL_MATRIX[3].xyz;
	eye = off * mat3(MODEL_MATRIX) / vec3(dot(MODEL_MATRIX[0], MODEL_MATRIX[0]), dot(MODEL_MATRIX[1], MODEL_MATRIX[1]),
			dot(MODEL_MATRIX[2], MODEL_MATRIX[2]));
	vec3 world = melt((MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz, was);
	high = dot(world, ground.xyz) - ground.w;
	VERTEX = (VIEW_MATRIX * vec4(world, 1.0)).xyz;
	NORMAL = mat3(VIEW_MATRIX) * normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

// How much of the way from the eye to what can be seen there is over at the last cut.
float last_cut() {
	vec2 from = measure(eye);
	vec2 way = measure(spot) - from;
	float share = 0.0;
	float bent = from.x + bend * from.y * from.y;
	if (bent < limits.x || bent > limits.y) {
		float goal = bent < limits.x ? limits.x : limits.y;
		share = 1.0;
		for (int i = 0; i < 4; i++) {
			vec2 now = from + way * share;
			share -= (now.x + bend * now.y * now.y - goal) / (way.x + 2.0 * bend * now.y * way.y);
		}
	}
	if (from.y < limits.z) {
		share = max(share, (limits.z - from.y) / way.y);
	} else if (from.y > limits.w) {
		share = max(share, (limits.w - from.y) / way.y);
	}
	return share;
}

void fragment() {
	float edge = min(min(to_cut(measure(spot), was), to_hole(was)), to_fire(was));
	if (edge < 0.0 || high < -0.03) {
		discard;
	}
	DEPTH = FRAGCOORD.z;
	vec3 shown = inside;
	if (FRONT_FACING) {
		float facing = clamp(dot(normalize(NORMAL), VIEW), 0.0, 1.0);
		shown = painted(color) * mix(rim, 1.0, smoothstep(0.1, 0.6, facing));
		if (soot > 0.0) {
			float patches = hills(was * 6.5) * 0.7 + hills(was * 17.0) * 0.3;
			float black = smoothstep(0.0, 0.05, soot - patches);
			shown = mix(shown, BLACK * mix(1.0, 2.6, facing), black);
			float ember = 1.0 - smoothstep(0.0, 0.06, abs(soot - patches - 0.03));
			shown = mix(shown, mix(glow, vec3(1.0, 0.85, 0.5), ember * ember), ember * embers);
		}
	} else {
		// Whatever is cut through looks solid: its far side is drawn where the cut is.
		vec3 cut = mix(eye, spot, last_cut());
		vec3 beside = vec3(cut.x, max(abs(cut.y) - thickness.y, 0.0), cut.z);
		if (length(beside) < thickness.x) {
			vec4 there = PROJECTION_MATRIX * (VIEW_MATRIX * (MODEL_MATRIX * vec4(cut, 1.0)));
			DEPTH = there.z / there.w;
		}
	}
	float hot = max(heat, 1.0 - clamp(edge / max(seam, 0.0001), 0.0, 1.0));
	ALBEDO = mix(mix(shown, glow, smoothstep(0.0, 0.5, hot)), vec3(1.0), smoothstep(0.5, 1.0, hot));
}
