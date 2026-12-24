shader_type spatial;

// Plain colour, plus a bright strip along the edges that can be boosted off.

uniform vec3 color : source_color = vec3(0.5);
uniform vec3 trim : source_color = vec3(1.0);
uniform vec3 half_size = vec3(1.0);
uniform int shape = 0; // 0 box, 1 ramp, 2 pillar
uniform bool trimmed = false;
// Sides without a trim: 1 is -x, 2 is +x, 4 is -z, 8 is +z and 16 the top.
uniform int joined = 0;
uniform float trim_width = 0.09;

varying vec3 local;
varying vec3 local_normal;

void vertex() {
	local = VERTEX;
	local_normal = NORMAL;
}

// 1 where distance is below width, with a soft edge one pixel wide.
float strip(float distance, float width) {
	float pixel = fwidth(distance);
	return 1.0 - smoothstep(width - pixel, width + pixel, distance);
}

// Distance from this point to the nearer of two opposite sides of a box, or to
// neither if they are joined to something.
float side_distance(float place, float half_width, int low_side, int high_side) {
	float low = (joined & low_side) != 0 ? 1000.0 : half_width + place;
	float high = (joined & high_side) != 0 ? 1000.0 : half_width - place;
	return min(low, high);
}

// Distance from this point to the nearest edge worth marking.
float edge_distance() {
	float below_top = half_size.y - local.y;
	if (shape == 0) {
		float along_x = side_distance(local.x, half_size.x, 1, 2);
		float along_z = side_distance(local.z, half_size.z, 4, 8);
		if (local_normal.y > 0.9) {
			return min(along_x, along_z);
		}
		if (abs(local_normal.y) < 0.1) {
			float top = (joined & 16) != 0 ? 1000.0 : below_top;
			return min(abs(local_normal.x) > 0.5 ? along_z : along_x, top);
		}
	} else if (shape == 1) {
		if (local_normal.y > 0.1) {
			return half_size.x - local.x;
		}
		if (local_normal.x > 0.9) {
			return below_top;
		}
	} else {
		return local_normal.y > 0.9
				? min(half_size.x, half_size.z) - length(local.xz)
				: below_top;
	}
	return 1000.0;
}

void fragment() {
	ALBEDO = color;
	if (trimmed) {
		ALBEDO = mix(color, trim, strip(edge_distance(), trim_width));
	}
	ROUGHNESS = 0.9;
	SPECULAR = 0.2;
}
