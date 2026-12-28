shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx, cull_disabled;
#include "res://shaders/surface.gdshaderinc"
#include "res://shaders/forest_wind.gdshaderinc"
uniform sampler2D spray : source_color, filter_linear_mipmap, repeat_disable;
uniform float wind = 1.0;
uniform vec4 sightline = vec4(.162,.171,7.2,1.);
varying vec3 paint;

void vertex() {
	vec3 branch = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	float t = TIME*wind;
	float gust = sin(dot(branch,vec3(.67,.41,.37)) + t*1.27);
	float flutter = sin(dot(branch,vec3(1.3,1.7,.98)) - t*2.17);
	VERTEX += (twig_bend(branch,TIME) + vec3(.081*gust, .057*flutter, .042*gust)*COLOR.a) * wind;
	NORMAL = normalize(NORMAL+vec3(.058*gust,.079*flutter,.041*gust)*COLOR.a*wind);
	float light = smoothstep(.13,.73,COLOR.g+.18*NORMAL.y+.16*COLOR.a);
	vec3 leaf = mix(vec3(.012,.089,.068),vec3(.109,.37,.055),light);
	paint = mix(leaf,vec3(.68,.79,.082),smoothstep(.55,1.,light)*(.25+.75*COLOR.a));
}

void fragment() {
	vec4 leaves = texture(spray,UV,.28);
	vec3 plane = normalize(cross(dFdx(VERTEX),dFdy(VERTEX)));
	float coverage = smoothstep(.013,.16,abs(dot(plane,VIEW)));
	float z = -VERTEX.z;
	if (z<sightline.z && PROJECTION_MATRIX[3][3]<.5) {
		vec2 offset = VERTEX.xy+z*sightline.xy;
		float distance_to_actor = length(offset)*sightline.w;
		float actor = (1.-smoothstep(.91+.034*z,1.77+.083*z,distance_to_actor))
			* (1.-smoothstep(-2.34,.0,z-sightline.z));
		float visibility = smoothstep(.82,2.38,z)*(1.-actor);
		float noise = fract(52.982*fract(dot(FRAGCOORD.xy,vec2(.06711056,.00583715))));
		coverage *= smoothstep(-.21,.21,visibility-mix(.21,.79,noise));
	}
	ALPHA = leaves.a*coverage;
	ALPHA_SCISSOR_THRESHOLD = .45;
	float face = smoothstep(.13,.32,leaves.g);
	float golden = smoothstep(.65,.96,leaves.r/max(.01,leaves.g));
	ALBEDO = paint*(.67+.48*face)+vec3(.17,.073,.003)*golden;
	ALBEDO += vec3(.12,.11,.016)*smoothstep(.46,.73,leaves.g);
	BACKLIGHT = ALBEDO * vec3(.48,.57,.21);
	surface_detail(MOSS_MAP,UV,VERTEX,.39,-.16,NORMAL,ROUGHNESS);
}
