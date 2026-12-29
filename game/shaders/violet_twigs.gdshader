shader_type spatial;
render_mode unshaded, fog_disabled;
#include "res://shaders/violet_light.gdshaderinc"
#include "res://shaders/clear_view.gdshaderinc"
uniform sampler2D rind : source_color, filter_linear_mipmap, repeat_enable;
varying vec3 light;
varying vec4 haze;
void vertex() {
	vec3 world = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	haze = reach_haze(world,world-CAMERA_POSITION_WORLD);
	float incidence = max(.0,dot(NORMAL,REACH_SUN));
	float sky = .5+.5*NORMAL.y;
	float sun = .65+.35*sin(dot(world,vec3(-.67,-.42,.39)));
	light = (vec3(.37,.43,.47)*(.44+.71*sky)+vec3(1.61,1.23,.94)*sun*incidence)*COLOR.r;
	light *= vec3(.78,.66,.51);
}
void fragment() {
	if (covers_climber(VERTEX,FRAGCOORD.xy,vec2(1.75,2.11))) {
		discard;
	}
	vec3 bark = texture(rind,UV).rgb;
	vec3 body = mix(bark,vec3(.062,.108,.039),COLOR.g)*light;
	ALBEDO = mix(body,haze.rgb,haze.a);
}
