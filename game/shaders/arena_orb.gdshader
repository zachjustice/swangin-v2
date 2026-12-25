shader_type spatial;
render_mode unshaded;

uniform vec3 core : source_color;
uniform vec3 swirl : source_color;
uniform float surge;
varying vec3 local;

void vertex() {
	local = normalize(VERTEX);
}

void fragment() {
	vec3 p = normalize(local);
	float t = TIME * 0.8;
	float wave = p.y + 0.3 * sin(3.5 * p.x + t) + 0.16 * sin(4.0 * p.z - t);
	float flow = sin(5.0 * wave + t) * 0.5 + 0.5;
	float rim = 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	vec3 color = mix(core, swirl, smoothstep(0.08, 0.9, flow));
	vec3 h = normalize(VIEW + normalize(vec3(-0.63, 0.75, 0.2)));
	float glint = smoothstep(0.984, 0.994, dot(NORMAL, h));
	float band = 1.0 - smoothstep(0.0, 0.044, abs(wave + 0.16));
	ALBEDO = color * (1.06 + 0.4 * rim) + vec3(1.0, 0.92, 0.84)
			* (glint + 2.0 * pow(rim, 3.0) + band * 0.48 + surge * 0.42);
}
