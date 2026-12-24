shader_type spatial;
render_mode unshaded, depth_test_disabled, depth_draw_never, world_vertex_coords, shadows_disabled, fog_disabled;
stencil_mode read, write, compare_not_equal, 1;

// The shape of somebody who was given away, in front of every wall. Drawn twice: filled
// in, and a little bigger for the line around it.
//
// Fighters and guns leave a 1 in the stencil wherever they can be seen, and so does
// this. So it only paints what a wall hides, and nothing twice.

// How clearly it shows is the last part.
uniform vec4 color : source_color = vec4(1.0);
// How much of that is left inside the line.
uniform float fill = 1.0;
// Metres it is bigger, for each metre of distance.
uniform float grown = 0.0;

void vertex() {
	VERTEX += normalize(NORMAL) * grown * distance(VERTEX, CAMERA_POSITION_WORLD);
}

void fragment() {
	ALBEDO = color.rgb;
	ALPHA = color.a * fill;
}
