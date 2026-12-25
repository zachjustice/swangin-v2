shader_type sky;

uniform vec3 zenith : source_color;
uniform vec3 horizon : source_color;
uniform vec3 nadir : source_color;
uniform vec3 sun : source_color;
uniform float night;

float stars(vec3 d) {
	vec3 p = d * 54.0;
	vec3 c = floor(p);
	float seed = fract(sin(dot(c, vec3(14.5, 91.02, 73.7))) * 2123.5);
	float size = mix(0.04, 0.13, seed);
	float diffuse = 1.0 - smoothstep(0.0, size, length(fract(p) - 0.5));
	return diffuse * smoothstep(0.80, 0.96, seed);
}

void sky() {
	vec3 d = EYEDIR;
	float h = d.y;
	vec3 upper = mix(horizon, zenith, 1.0 - exp(-6.0 * max(0.0, h + 0.08)));
	COLOR = mix(upper, nadir, 1.0 - exp(-5.0 * max(0.0, -h - 0.08)));
	vec3 towards_sun = normalize(vec3(-0.37, 0.61, -1.0));
	float r = distance(d, towards_sun);
	COLOR += sun * (0.5 * exp(-5.5 * r) + 0.3 * exp(-18.0 * r));
	COLOR = mix(COLOR, sun * 1.4, 1.0 - smoothstep(0.061, 0.064, r));
	COLOR += sun * (1.0 - smoothstep(0.0005, 0.002, abs(r - 0.083))) * 0.28;
	if (night > 0.0) {
		COLOR += vec3(0.90, 0.96, 1.0) * stars(d) * night * smoothstep(0.02, 0.35, h);
	}
}
