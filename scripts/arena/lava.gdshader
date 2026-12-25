shader_type spatial;
render_mode unshaded, shadows_disabled;

// Lava, or molten metal: dark plates of crust that drift about, and between them the heat.
// Nothing else in an arena has this colour. With other colours it is water in the sun.

uniform vec3 crust : source_color = vec3(0.25, 0.07, 0.06);
uniform vec3 glow : source_color = vec3(1.0, 0.33, 0.05);
uniform vec3 hot : source_color = vec3(1.0, 0.78, 0.30);
// Metres from one plate to the next.
uniform float plate = 1.9;
// How wide it is between them, in plates.
uniform float gap = 0.12;

varying vec2 place;

void vertex() {
	place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

vec2 middle_of(vec2 cell) {
	vec2 any = fract(sin(vec2(dot(cell, vec2(127.1, 311.7)), dot(cell, vec2(269.5, 183.3)))) * 43758.5453);
	return cell + 0.5 + 0.36 * sin(TIME * (0.22 + 0.3 * any.yx) + 6.283 * any);
}

// How far it is to the edge of the plate, in plates.
float to_edge(vec2 at) {
	vec2 cell = floor(at);
	float nearest = 8.0;
	vec2 here = vec2(0.0);
	for (int x = -1; x <= 1; x++) {
		for (int y = -1; y <= 1; y++) {
			vec2 to = middle_of(cell + vec2(float(x), float(y))) - at;
			if (dot(to, to) < nearest) {
				nearest = dot(to, to);
				here = to;
			}
		}
	}
	float edge = 8.0;
	for (int x = -2; x <= 2; x++) {
		for (int y = -2; y <= 2; y++) {
			vec2 to = middle_of(cell + vec2(float(x), float(y))) - at;
			vec2 between = to - here;
			if (dot(between, between) > 0.0001) {
				edge = min(edge, dot(0.5 * (here + to), normalize(between)));
			}
		}
	}
	return edge;
}

void fragment() {
	vec2 at = place / plate + 0.12 * sin(place.yx * 1.7 + TIME * 0.4);
	float edge = to_edge(at);
	float pixel = max(fwidth(edge), 0.002);
	float beat = 0.5 + 0.5 * sin(TIME * 0.7 + place.x * 0.6 + place.y * 0.9);
	float heat = gap * (1.0 + 0.42 * beat);
	vec3 color = mix(glow, crust, smoothstep(heat - pixel, heat + pixel, edge));
	color = mix(hot, color, smoothstep(heat * 0.42 - pixel, heat * 0.42 + pixel, edge));
	ALBEDO = color;
}
