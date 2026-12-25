shader_type spatial;

uniform vec3 base : source_color;
varying vec2 deck;

void vertex() {
	deck = VERTEX.xz;
}

void fragment() {
	// Small moulded dimples. Fade out before the spacing gets subpixel.
	vec2 tile = deck * 4.0;
	vec2 footprint = fwidth(tile);
	float fade = 1.0 - smoothstep(0.12, 0.34, max(footprint.x, footprint.y));
	tile.x += 0.5 * mod(floor(tile.y), 2.0);
	vec2 cell = fract(tile) - 0.5;
	float edge = smoothstep(3.1, 5.45, max(abs(deck.x), abs(deck.y)));
	float recess = 1.0 - smoothstep(0.042, 0.14, length(cell));
	float highlight = 1.0 - smoothstep(0.04, 0.12, length(cell - vec2(0.0, 0.045)));
	ALBEDO = base * (1.0 - 0.30 * edge + fade * (0.21 * highlight - 0.4 * recess));
	ROUGHNESS = 0.66;
	SPECULAR = 0.24;
}
