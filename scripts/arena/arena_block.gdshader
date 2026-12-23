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

void fragment() {
	// Distance from this point to the nearest edge worth marking.
	float edge = 1000.0;
	vec3 inside = half_size - abs(local);
	if (shape == 0) {
		if (local_normal.y > 0.9) {
			edge = min(inside.x, inside.z);
		} else if (abs(local_normal.y) < 0.1) {
			float corner = abs(local_normal.x) > 0.5 ? inside.z : inside.x;
			edge = min(corner, half_size.y - local.y);
		}
	} else if (shape == 2) {
		edge = local_normal.y > 0.9
				? min(half_size.x, half_size.z) - length(local.xz)
				: half_size.y - local.y;
	}
	float strip = trimmed ? 1.0 - smoothstep(-fwidth(edge), fwidth(edge), edge - trim_width) : 0.0;
	ALBEDO = mix(color, trim, strip);
	ROUGHNESS = 0.9;
	SPECULAR = 0.2;
}
