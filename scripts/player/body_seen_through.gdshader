shader_type spatial;
render_mode unshaded, depth_test_disabled, depth_draw_never, world_vertex_coords, shadows_disabled, fog_disabled;
stencil_mode read, write, compare_not_equal, 1;

// The shape of somebody who was given away, in front of every wall. Drawn three times:
// filled in, a little bigger for the line around it, and bigger still for a dark line
// around that, which stands out from walls of any color.
//
// Fighters and guns leave a 1 in the stencil wherever they can be seen, and so does
// this. So it only paints what a wall hides, and nothing twice.

// How clearly it shows is the last part.
uniform vec4 color : source_color = vec4(1.0);
// How much of that is left inside the line.
uniform float fill = 1.0;
// How much bigger it is on the screen, as a share of half its height. That makes the
// lines equally thin near, far away and through a scope.
uniform float grown = 0.0;
uniform bool is_dark = false;

const vec3 DARK = vec3(0.007, 0.009, 0.018);

void vertex() {
	VERTEX += normalize(NORMAL) * grown * distance(VERTEX, CAMERA_POSITION_WORLD) / abs(PROJECTION_MATRIX[1][1]);
}

void fragment() {
	ALBEDO = is_dark ? DARK : color.rgb;
	ALPHA = color.a * fill;
}
