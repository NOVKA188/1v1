shader_type spatial;

// Plain colour, plus a bright strip along the edges that can be boosted off.

uniform vec3 color : source_color = vec3(0.5);
uniform vec3 trim : source_color = vec3(1.0);
uniform vec3 half_size = vec3(1.0);
uniform int shape = 0; // 0 box, 1 ramp, 2 pillar
uniform bool trimmed = false;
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

// Distance from this point to the nearest edge worth marking.
float edge_distance() {
	vec3 inside = half_size - abs(local);
	float below_top = half_size.y - local.y;
	if (shape == 0) {
		if (local_normal.y > 0.9) {
			return min(inside.x, inside.z);
		}
		if (abs(local_normal.y) < 0.1) {
			return min(abs(local_normal.x) > 0.5 ? inside.z : inside.x, below_top);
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
