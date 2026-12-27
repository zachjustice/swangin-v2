shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx, cull_disabled;
#include "res://shaders/surface.gdshaderinc"
varying vec3 p;
varying vec3 slope;

void vertex() {
	p = VERTEX;
	slope = NORMAL;
}

void fragment() {
	float meadow = smoothstep(.54,.63,abs(slope.y));
	vec3 stone = vec3(.116,.197,.195);
	vec3 ground = mix(stone,vec3(.106,.274,.147),meadow);
	float shore = 1.-smoothstep(-61.8,-61.24,p.y);
	ALBEDO = mix(ground,vec3(.69,.577,.327),shore);
	surface_detail(meadow>.5 ? MOSS_MAP : STONE_MAP,p.xz*.034,VERTEX,.67,.0,NORMAL,ROUGHNESS);
}
