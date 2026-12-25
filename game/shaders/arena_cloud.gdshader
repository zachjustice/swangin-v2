shader_type spatial;
render_mode unshaded, fog_disabled;

uniform vec3 shade : source_color;
uniform vec3 cotton : source_color;
uniform vec3 mist : source_color;
varying vec3 world_normal;
varying float haze;

void vertex() {
	world_normal = normalize(MODEL_NORMAL_MATRIX * NORMAL);
	haze = smoothstep(80.0, 260.0, length((MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz));
}

void fragment() {
	vec3 n = normalize(world_normal);
	float light = dot(n, normalize(vec3(-0.43, 0.85, 0.30)));
	float edge = pow(1.0 - abs(dot(NORMAL, VIEW)), 3.0);
	float t = smoothstep(-0.6, 0.55, light) * 0.9 + edge * 0.16;
	ALBEDO = mix(mix(shade, cotton, t), mist, haze * 0.4);
}
