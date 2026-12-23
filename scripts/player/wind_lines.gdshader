shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled, skip_vertex_transform;

// Streaks that hang still in the air, repeated around the camera so that a few
// fill the whole arena. VERTEX is a random spot in a unit box, the same for all
// four corners of a streak. UV says which corner it is.

// The way the player moves, as long as a streak should be, in metres.
uniform vec3 travel = vec3(0.0, 0.0, 1.0);
uniform float strength : hint_range(0.0, 1.0) = 0.0;
// Half are light, to show against walls, and half dark, for the floor and sky.
uniform vec3 light : source_color = vec3(1.0);
uniform vec3 dark : source_color = vec3(0.36, 0.43, 0.6);

const vec3 BOX = vec3(18.0, 12.0, 18.0);
// Share of the distance, so that every streak looks equally thin.
const float WIDTH = 0.0045;

varying float shown;
varying vec3 color;

void vertex() {
	vec3 spot = mod(VERTEX * BOX - CAMERA_POSITION_WORLD, BOX) - BOX * 0.5;
	float away = length(spot);
	color = fract(VERTEX.y * 91.0) < 0.5 ? light : dark;
	vec3 across = normalize(cross(travel, spot) + vec3(0.0001, 0.0, 0.0));

	// Keep the middle of the view clear, and fade in and out with distance.
	vec3 seen = normalize(mat3(VIEW_MATRIX) * spot);
	shown = strength
			* smoothstep(0.2, 0.6, length(seen.xy))
			* smoothstep(1.0, 2.5, away)
			* (1.0 - smoothstep(6.0, 9.0, away));

	spot += travel * (UV.x - 0.5) + across * (UV.y - 0.5) * WIDTH * away;
	VERTEX = mat3(VIEW_MATRIX) * spot;
}

void fragment() {
	ALBEDO = color;
	ALPHA = shown * 4.0 * UV.x * (1.0 - UV.x);
}
