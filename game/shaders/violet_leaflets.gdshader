shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled;

#include "res://shaders/violet_light.gdshaderinc"
#include "res://shaders/clear_view.gdshaderinc"
#include "res://shaders/violet_wind.gdshaderinc"

uniform sampler2D foliage : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
varying vec4 haze;
varying vec3 tint;
varying float sunlit;

void vertex() {
	vec3 p = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	VERTEX += breeze(p,TIME)*.061*COLOR.a;
	vec3 n = normalize(NORMAL);
	haze = reach_haze(p,p-CAMERA_POSITION_WORLD);
	sunlit = reach_dapple(p);
	float sky = smoothstep(-.62,.92,n.y);
	float direct = .71*abs(dot(n,REACH_SUN))+.29*sky;
	float bright = sunlit*direct*(.51+.49*COLOR.a);
	tint = COLOR.rgb*mix(vec3(.23,.292,.258),vec3(1.43,1.17,.81),bright*bright);
	tint += vec3(.196,.18,.073)*sunlit*COLOR.a;
}

void fragment() {
	if (covers_climber(VERTEX,FRAGCOORD.xy,vec2(1.75,2.11))) {
		discard;
	}
	vec4 cluster = texture(foliage,UV,-.75);
	if (cluster.a<.503+.26*(1.-abs(dot(NORMAL,VIEW)))) {
		discard;
	}
	vec3 blade = tint*(cluster.rgb+.12*cluster.ggg);
	blade += vec3(.002,.008,.009)+.04*sunlit*cluster.rgb;
	ALBEDO = mix(blade,haze.rgb,haze.a);
}
