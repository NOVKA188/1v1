shader_type spatial;

// Many blocks in one mesh. Each corner knows the colour of its block, how far it is to an
// edge that can be boosted off, and where on its face it is, which is all that the lines
// of a pattern need.

uniform vec3 trim : source_color = vec3(1.0);
uniform float trim_width = 0.09;

const int TILES = 1;
const int BEAMS = 2;
const int BOARDS = 3;
const int SLABS = 4;
const int WAVES = 5;
const int STRIPES = 6;
const int GRID = 7;

varying flat vec3 paint;
varying flat vec3 accent;
varying flat float glow;
varying flat vec2 measure; // metres between two lines, and the height of the face

vec3 to_linear(vec3 color) {
	return mix(pow((color + vec3(0.055)) / 1.055, vec3(2.4)), color / 12.92, lessThan(color, vec3(0.04045)));
}

void vertex() {
	paint = to_linear(COLOR.rgb);
	accent = to_linear(CUSTOM0.rgb);
	glow = CUSTOM0.a;
	measure = CUSTOM1.xy;
}

// 1 where distance is below width, with a soft edge one pixel wide. Lines thinner than a
// pixel get fainter instead of flickering.
float strip(float distance, float width) {
	float pixel = max(fwidth(distance), 1e-5);
	return (1.0 - smoothstep(width - pixel, width + pixel, distance)) * min(2.0 * width / pixel, 1.0);
}

// The same for lines that repeat. The pixel is measured where nothing jumps.
float lines(float place, float spacing, float width) {
	float pixel = max(fwidth(place), 1e-5);
	float distance = abs(place - round(place / spacing) * spacing);
	return (1.0 - smoothstep(width - pixel, width + pixel, distance)) * min(2.0 * width / pixel, 1.0);
}

void fragment() {
	int pattern = int(UV2.y + 0.5);
	float line = 0.0;
	if (pattern == TILES) {
		line = lines(UV.x, measure.x, 0.05);
	} else if (pattern == BEAMS) {
		line = lines(UV.x, measure.x, 0.1);
		line = max(line, strip(UV.y, 0.24));
		line = max(line, strip(measure.y - UV.y, 0.2));
	} else if (pattern == BOARDS) {
		line = lines(UV.x, measure.x, 0.03);
	} else if (pattern == SLABS) {
		line = lines(UV.y, measure.x, 0.025);
		// Every other row is shifted by half a slab.
		float row = floor(UV.y / measure.x + 0.5);
		line = max(line, lines(UV.x + mod(row, 2.0) * measure.x * 0.5, measure.x, 0.025));
	} else if (pattern == WAVES) {
		// Short bright strokes that drift along.
		float row = floor(UV.x / measure.x + 0.5);
		float drift = UV.y + sin(row * 12.9) * 7.0 + TIME * 0.5;
		float bend = 0.18 * sin(UV.y * 1.3 + TIME * 0.6 + row);
		line = lines(UV.x + bend, measure.x, 0.045) * smoothstep(0.35, 0.6, sin(drift * 1.1));
	} else if (pattern == STRIPES) {
		// As broad as what is left between them.
		line = lines(UV.x, measure.x, measure.x * 0.25);
	} else if (pattern == GRID) {
		line = max(lines(UV.x, measure.x, 0.012), lines(UV.y, measure.x, 0.012));
	}
	ALBEDO = mix(paint, accent, line);
	ALBEDO = mix(ALBEDO, trim, strip(UV2.x, trim_width));
	EMISSION = paint * glow * (1.0 - line);
	ROUGHNESS = 0.9;
	SPECULAR = 0.2;
}
