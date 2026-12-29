shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, fog_disabled;
#include "res://shaders/violet_wind.gdshaderinc"
#include "res://shaders/violet_light.gdshaderinc"

varying flat vec4 pollen;

void vertex() {
	vec3 world = MODEL_MATRIX[3].xyz;
	vec4 seed = INSTANCE_CUSTOM;
	float phase = TIME*(.37+.49*seed.x)+TAU*seed.y;
	vec3 wind = breeze(world,TIME);
	world += vec3(1.35*sin(phase*.43),.62*cos(phase),.78*cos(phase*.77));
	world += wind*(.58+.63*seed.z);
	vec3 eye = (VIEW_MATRIX*vec4(world,1.)).xyz;
	float fade = smoothstep(2.8,7.,-eye.z)*(1.-smoothstep(18.,41.,-eye.z));
	float size = max(.016+.023*seed.z,-eye.z*.0025);
	eye.xy += VERTEX.xy*min(.068,size);
	POSITION = PROJECTION_MATRIX*vec4(eye,1.);
	float sun = reach_dapple(world);
	float glint = smoothstep(.51,.98,sin(phase*2.39+seed.w*TAU));
	vec3 tint = mix(vec3(.17,.157,.092),vec3(1.34,1.06,.57),sun);
	pollen = vec4(tint,fade*(.2+.8*sun)*(.19+.49*glint));
}

void fragment() {
	vec2 p = UV-.5;
	ALBEDO = pollen.rgb;
	ALPHA = pollen.a*(1.-smoothstep(.008,.209,dot(p,p)));
}
