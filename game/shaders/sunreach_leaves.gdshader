shader_type spatial;
render_mode fog_disabled, ambient_light_disabled, specular_disabled, cull_disabled;

#include "res://shaders/sunreach_view.gdshaderinc"
#include "res://shaders/sunreach_haze.gdshaderinc"

uniform sampler2D sprays : filter_linear_mipmap, repeat_disable;
uniform bool clay = false;
uniform vec3 sun;
uniform float breeze;

varying vec3 normal;
varying vec3 world;
varying float scatter;
varying vec3 direct;

void vertex() {
	vec3 p = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	float wave = sin(dot(p,vec3(.106,.092,.183))+breeze*1.65);
	float flutter = sin(dot(p,vec3(1.262,.83,.441))-breeze*3.13);
	float swish = sin(dot(p,vec3(.38,.52,.67))-breeze*2.13);
	vec3 offset = vec3(.128*wave+.052*swish,.045*swish+.034*flutter,.067*wave);
	offset.xz += fork_gust(p,p.xz-p.y*(sun.xz/sun.y),breeze);
	if (PROJECTION_MATRIX[3][3]<.5) {
		VERTEX.y += part_shoots((MODELVIEW_MATRIX*vec4(VERTEX,1.)).xyz,VIEW_MATRIX[1].xyz)*UV2.x;
	}
	VERTEX += offset*UV2.x;
	world = p+offset*UV2.x;
	normal = COLOR.rgb*2.-1.;
	normal += vec3(.052*swish,.078*flutter,.042*wave)*UV2.x;
}

void fragment() {
	vec4 blade = texture(sprays,UV,-.27);
	if (blade.a<.46 || (PROJECTION_MATRIX[3][3]<.5 && in_the_way(VERTEX,FRAGCOORD.xy,1.))) {
		discard;
	}
	vec2 tilt = blade.gb-.5;
	vec3 n = normalize(normal+vec3(tilt.x,.72*tilt.y,-.53*tilt.x+.27*tilt.y));
	float shine = dot(n,sun);
	float tint = COLOR.a;
	float high = clamp(.31+.21*n.y+.22*tint+.58*(blade.r-.5),.0,1.);
	float top = smoothstep(.12,.79,shine+.36*(blade.r-.47)+.22*(tint-.5));
	float behind = max(.0,-dot(mat3(INV_VIEW_MATRIX)*VIEW,sun));
	scatter = behind*behind*behind;
	if (clay) {
		ALBEDO = vec3(.35,.35,.315)*(.71+.37*high);
		EMISSION = ALBEDO*vec3(.29,.35,.53)*(.63+.37*high);
		direct = vec3(.83*max(.0,shine)+.13);
	} else {
		vec3 green = mix(vec3(.002,.018,.028),vec3(.036,.105,.037),high*high);
		vec3 gold = mix(vec3(.057,.169,.029),vec3(.68,.55,.022),smoothstep(.29,.85,high));
		float edge = smoothstep(.69,.79,.59*high+.26*top+.23*blade.r);
		vec3 light = mix(gold,vec3(1.91,.83,.034),edge);
		float band = smoothstep(.19,.29,shine+high*.46-.16);
		float day = .085+.41*top+.42*band;
		ALBEDO = vec3(1.);
		EMISSION = green*(.49+.81*blade.r)+vec3(.013,.021,.009)*top;
		EMISSION += vec3(.037,.034,.013)*scatter*high;
		direct = light*day*(.59+.57*blade.r);
	}
	vec4 fog = canopy_haze(world,CAMERA_POSITION_WORLD,sun,breeze);
	ALBEDO *= 1.-fog.w;
	EMISSION = mix(EMISSION,fog.xyz,fog.w);
}

void light() {
	if (clay) {
		DIFFUSE_LIGHT += direct*ATTENUATION*LIGHT_COLOR/PI;
	} else if (LIGHT_IS_DIRECTIONAL) {
		float shade = mix(ATTENUATION,smoothstep(.29,.76,ATTENUATION),.43);
		DIFFUSE_LIGHT += direct*(.09+.91*shade)*vec3(1.+scatter*.36,1.+scatter*.09,1.);
	}
}
