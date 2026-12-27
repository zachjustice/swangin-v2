shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx, cull_disabled;
#include "res://shaders/surface.gdshaderinc"

// Wrists trail the downstroke. Feathers open on recovery. Glide with zero fold. Model
// span is 1.98 m.
instance uniform float beat = 0.;
instance uniform float stroke = 0.;
instance uniform float pitch = 0.;
instance uniform float fan = 0.;
instance uniform float bank = 0.;
varying float body;
varying vec3 coords;

mat2 rotate(float a) {
	float s = sin(a);
	float c = cos(a);
	return mat2(vec2(c,s),vec2(-s,c));
}

void vertex() {
	coords = VERTEX;
	body = 1.-step(.5,UV.x);
	if (UV.x>.5 && UV.x<1.5) {
		float x = sign(VERTEX.x);
		float reach = abs(VERTEX.x);
		float wrist = smoothstep(.48,.72,reach);
		float flex = .13*sin(beat-.84)*stroke;
		float shoulder = pitch+cos(beat)*stroke+x*bank;
		float bend = (-.062 + stroke*(-.33*sin(beat)-.26*smoothstep(-.72,.62,-sin(beat))))*wrist;
		float pivot = x*.53;
		VERTEX.x -= pivot;
		VERTEX.xy = rotate(x*bend)*VERTEX.xy;
		VERTEX.x += pivot;
		VERTEX.yz = rotate(flex*wrist)*VERTEX.yz;
		VERTEX.x -= x*.044;
		VERTEX.xy = rotate(x*shoulder)*VERTEX.xy;
		VERTEX.x += x*.044;
		NORMAL.xy = rotate(x*(shoulder+bend))*NORMAL.xy;
	} else if (UV.x>1.5) {
		VERTEX.x *= 1.+fan*UV.y;
		VERTEX.y += (-.12*pitch+bank*VERTEX.x)*UV.y;
	}
}

void fragment() {
	vec3 plumage = clamp(COLOR.rgb,vec3(.0),vec3(.93));
	float grain = sin(coords.x*499.+coords.z*86.)*sin(coords.y*317.+coords.x*23.);
	ALBEDO = plumage*(1.+.089*grain);
	surface_detail(WEAR_MAP,coords.xz*2.4,VERTEX,.59,.1,NORMAL,ROUGHNESS);
	EMISSION = plumage*mix(.14,.056,body);
}
