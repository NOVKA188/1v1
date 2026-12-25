shader_type sky;

// The sky over a small town in the evening: plain bands of colour, a big low sun and three
// rows of hills, drawn like cut paper. Nothing in it moves with TIME, or the engine would
// work out the light of the whole sky anew for every picture, which takes longer than all
// the rest of the town.

uniform vec3 high : source_color = vec3(0.36, 0.52, 0.74);
uniform vec3 middle : source_color = vec3(0.86, 0.80, 0.78);
uniform vec3 low : source_color = vec3(1.0, 0.80, 0.56);
uniform vec3 sun : source_color = vec3(1.0, 0.93, 0.74);
uniform vec3 far_hills : source_color = vec3(0.80, 0.66, 0.62);
uniform vec3 near_hills : source_color = vec3(0.50, 0.52, 0.55);
// The sea of clouds that the hills come out of.
uniform vec3 below : source_color = vec3(0.95, 0.87, 0.83);
uniform vec3 cloud : source_color = vec3(1.0, 0.90, 0.82);
/** Where the sun stands: degrees around, counted like the turn of a light, and up. */
uniform vec2 sun_place = vec2(0.0, 12.0);
uniform float sun_size : hint_range(0.5, 20.0) = 4.5;

// The upper edge of a row of hills, in height over the horizon. It meets itself after one
// turn, because all waves fit into it a whole number of times.
float ridge(float around, float base, float size, float first, float shift) {
	return base
			+ size * 0.55 * sin(around * first + shift)
			+ size * 0.30 * sin(around * (first * 2.0 + 1.0) + shift * 1.7)
			+ size * 0.15 * sin(around * (first * 5.0 + 2.0) + shift * 2.3);
}

float above(float height, float edge) {
	float pixel = max(fwidth(height), 0.0004) * 1.5;
	return smoothstep(edge - pixel, edge + pixel, height);
}

void sky() {
	float height = EYEDIR.y;
	float around = atan(EYEDIR.x, EYEDIR.z);
	vec3 color = mix(low, middle, smoothstep(0.0, 0.2, height));
	color = mix(color, high, smoothstep(0.12, 0.75, height));

	vec2 at = radians(sun_place);
	vec3 to_sun = vec3(sin(at.x) * cos(at.y), sin(at.y), cos(at.x) * cos(at.y));
	float near = dot(EYEDIR, to_sun);
	color = mix(color, sun, 0.55 * pow(max(near, 0.0), 14.0));
	float edge = cos(radians(sun_size));
	color = mix(color, sun * 1.15, smoothstep(edge - 0.0006, edge + 0.0006, near));

	// Long flat clouds.
	for (int i = 0; i < 4; i++) {
		float n = float(i);
		float y = 0.16 + 0.075 * n;
		float shape = sin(around * (2.0 + n) + n * 2.4) + 0.5 * sin(around * (5.0 + n) + n * 4.1);
		float thick = 0.011 * smoothstep(0.35, 1.3, shape);
		float in_cloud = 1.0 - smoothstep(thick - 0.0012, thick + 0.0012, abs(height - y));
		color = mix(color, cloud, 0.75 * in_cloud * step(0.0005, thick));
	}

	color = mix(mix(far_hills, low, 0.35), color, above(height, ridge(around, 0.105, 0.05, 3.0, 0.4)));
	color = mix(mix(far_hills, near_hills, 0.45), color, above(height, ridge(around, 0.066, 0.036, 4.0, 2.1)));
	color = mix(near_hills, color, above(height, ridge(around, 0.03, 0.022, 7.0, 4.0)));
	color = mix(color, below, smoothstep(0.012, -0.012, height));
	COLOR = color;
}
