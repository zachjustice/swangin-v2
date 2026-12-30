shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
#include "res://shaders/surface.gdshaderinc"

uniform bool sunreach = false;
instance uniform float spool;
instance uniform float slack;
instance uniform float lift;
instance uniform float occlusion = 0.0;
instance uniform bool local_hero = false;
instance uniform bool moonlit = false;
instance uniform vec4 turn_tip = vec4(0.);
instance uniform vec3 turn_leg = vec3(0.);
varying float lengthwise;
varying vec3 sightline;
varying vec3 turn_gap;

void vertex() {
	lengthwise = VERTEX.y+.5;
	if (local_hero) {
		VERTEX.xz *= 1.+.266*smoothstep(.16,1.15,lengthwise*spool);
	}
	VERTEX += (inverse(mat3(MODEL_MATRIX)) * vec3(0.,-slack,0.)) * sin(PI*lengthwise);
	sightline = (MODELVIEW_MATRIX*vec4(VERTEX,1.)).xyz;
	turn_gap = vec3(0.);
	if (local_hero && turn_tip.w>.0 && PROJECTION_MATRIX[3][3]<.5) {
		vec3 p = (VIEW_MATRIX*vec4(turn_tip.xyz,1.)).xyz;
		vec3 v = mat3(VIEW_MATRIX)*turn_leg;
		vec2 dir = v.xy*(-p.z)+p.xy*v.z;
		vec2 along = dir*inversesqrt(max(.00000001,dot(dir,dir)));
		vec2 shift = vec2(along.y,-along.x)*.36-along*.60;
		float scale = abs(PROJECTION_MATRIX[1][1]);
		vec2 center = p.xy*scale/max(.01,-p.z)+shift*(.052*turn_tip.w);
		turn_gap = vec3(sightline.xy*scale+center*sightline.z,p.z);
	}
}

void fragment() {
	float fade = occlusion;
	if (turn_gap.z<sightline.z && sightline.z<-.01) {
		float extent = -sightline.z*turn_tip.w;
		fade = max(fade,1.-smoothstep(.041*extent,.056*extent,length(turn_gap.xy)));
	}
	if (!local_hero) {
		fade = max(fade,1.-smoothstep(.56,3.21,-sightline.z));
		fade = max(fade,.88*(1.-smoothstep(.38,1.02,length(sightline.xy+vec2(.7,1.14))))
			*(1.-smoothstep(4.4,7.2,-sightline.z)));
	}
	float strands = (UV.x*3. + lengthwise*spool*7.5) * TAU;
	float wick = 1. - smoothstep(.06,.5,fwidth(strands)*.14);
	bool binding = lengthwise*spool<.18 || (1.-lengthwise)*spool < .16;
	vec2 fiber = vec2(UV.x,lengthwise*spool*3.);
	surface_detail(binding ? IRON_MAP : CLOTH_MAP,fiber,VERTEX,.8,-.13,NORMAL,ROUGHNESS);
	if (fade > .001 && fract(52.982*fract(dot(FRAGCOORD.xy,vec2(.06711,.00584))))<fade) {
		discard;
	}
	float braid = .5+.5*sin(strands);
	ALBEDO = mix(vec3(.021,.013,.008),vec3(.175,.11,.059),mix(.44,smoothstep(.07,.64,braid),wick));
	if (!local_hero) {
		ALBEDO = vec3(.064,.049,.041);
	}
	if (binding) {
		ALBEDO = vec3(.26,.134,.048);
		METALLIC = .48;
	}
	float rim = 1.-abs(dot(NORMAL,VIEW));
	EMISSION = ALBEDO * (.05+.16*lift)+vec3(.26,.19,.117)*pow(max(rim,.0),3.);
	if (local_hero) {
		EMISSION += vec3(.071,.042,.018) * (.51+lengthwise*.39+lift*.2);
		EMISSION += vec3(.23,.152,.068) * smoothstep(.41,.93,rim);
	}
	if (sunreach && local_hero) {
		float gold = .52+.48*mix(.59,smoothstep(.21,.69,braid),wick);
		EMISSION += vec3(.42,.184,.022)*gold*smoothstep(.04,.68,rim+.11);
	}
	if (moonlit) {
		float fiber_light = .41+.59*mix(.72,smoothstep(.19,.77,braid),wick);
		vec3 tint = local_hero ? vec3(.46,.215,.046) : vec3(.049,.072,.127);
		EMISSION += tint*fiber_light*(1.-.87*smoothstep(.36,.84,rim));
	}
}
