shader_type spatial;
render_mode unshaded;

uniform float angle;
varying vec3 local;

void vertex() {
	local = VERTEX;
	float c = cos(angle);
	float s = sin(angle);
	mat2 spin = mat2(vec2(c, s), vec2(-s, c));
	VERTEX.xy = spin * VERTEX.xy;
}

void fragment() {
	vec2 p = local.xz / 0.82;
	float radius = length(p);
	float bevel = smoothstep(0.73, 0.79, radius) - smoothstep(0.93, 0.98, radius);
	float star = 1.0 - smoothstep(0.42, 0.46, abs(p.x) * 1.4 + abs(p.y) * 0.78);
	float glint = pow(max(0.0, cos(p.x * 3.0 + p.y * 2.0 + angle)), 12.0);
	vec3 amber = mix(vec3(1.1, 0.23, 0.005), vec3(1.8, 0.85, 0.035), 0.5 + p.y * 0.45);
	ALBEDO = mix(amber, vec3(2.6, 1.95, 0.6), bevel + star) + glint * 0.55;
}
