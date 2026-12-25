shader_type spatial;
render_mode unshaded;
// See body_seen_through.gdshader.
stencil_mode write, 1;

// The same skin as in player_body.gdshader, of somebody who was cut in two. Only what is
// on one side of the cut is left, and at first it glows along there.

#include "res://scripts/paint/paint.gdshaderinc"

uniform vec3 color : source_color = vec3(1.0);
uniform vec3 glow : source_color = vec3(1.0);
uniform float rim = 0.68;
// Metres from the cut that still glow.
uniform float seam = 0.0;
// What is left lies further along the first three than the last one tells. The first few
// numbers of an instance belong to the paint.
instance uniform vec4 side : instance_index(4) = vec4(0.0, 1.0, 0.0, -1000.0);

varying float inside;

void vertex() {
	inside = dot(VERTEX, side.xyz) - side.w;
	paint_at = paint_place(VERTEX);
	paint_facing = NORMAL;
}

void fragment() {
	if (inside < 0.0) {
		discard;
	}
	float facing = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	vec3 skin = painted(color) * mix(rim, 1.0, smoothstep(0.1, 0.6, facing));
	float heat = 1.0 - clamp(inside / max(seam, 0.0001), 0.0, 1.0);
	ALBEDO = mix(mix(skin, glow, smoothstep(0.0, 0.5, heat)), vec3(1.0), smoothstep(0.5, 1.0, heat));
}
