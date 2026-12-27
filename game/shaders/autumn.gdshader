shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx, cull_disabled;
#include "res://shaders/surface.gdshaderinc"

uniform float time = 0.;
varying flat float mote;
varying vec3 hue;

mat2 spin(float a) {
	float s = sin(a);
	float c = cos(a);
	return mat2(vec2(c,s),vec2(-s,c));
}

void vertex() {
	vec3 p = MODEL_MATRIX[3].xyz;
	mote = INSTANCE_CUSTOM.a;
	vec3 seed = INSTANCE_CUSTOM.rgb;
	float t = time+seed.x*32.;
	float start = seed.z*time*.014;
	float h = fract(t*mix(.052,.013,mote)+start+seed.g);
	float phase = t+seed.g*4.3;
	vec3 shift = vec3(9.*h,17.-h*32.,1.8*sin(t*.33));
	shift += vec3(sin(phase*.78),.54*sin(1.83*phase),cos(phase*.92))*.81;
	shift.x += 1.4*sin(t*.62);
	vec3 world = p+shift;
	float depth = length(world-CAMERA_POSITION_WORLD);
	float visible = smoothstep(.0,.13,min(h,1.-h))*smoothstep(.81,3.91,depth);
	if (mote>.5) {
		float life = smoothstep(.06,.87,.5+.5*sin(t*2.7+17.92*seed.x));
		vec3 eye = (INV_VIEW_MATRIX*vec4(VERTEX,.0)).xyz;
		VERTEX = eye*(.009+seed.z*.016)*life;
		NORMAL = vec3(.0,1.,.0);
		hue = vec3(.71,.58,.34)*life;
	} else {
		UV = VERTEX.xz*vec2(9.,5.);
		mat2 a = spin(t*1.9+sin(phase*3.2));
		mat2 b = spin(t*.82+sin(t*.93));
		VERTEX.xy = a*VERTEX.xy;
		VERTEX.xz = b*VERTEX.xz;
		NORMAL.xy = a*NORMAL.xy;
		NORMAL.xz = b*NORMAL.xz;
		VERTEX *= .47+.52*seed.g;
		hue = mix(vec3(.099,.17,.042),COLOR.rgb,seed.g);
	}
	VERTEX = VERTEX*visible+shift;
}

void fragment() {
	ALBEDO = clamp(hue,vec3(.0),vec3(.69));
	surface_detail(MOSS_MAP,UV,VERTEX,.33,-.09,NORMAL,ROUGHNESS);
}
