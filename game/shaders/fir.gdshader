shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx, cull_disabled;
#include "res://shaders/surface.gdshaderinc"
uniform sampler2D sprays : source_color, filter_linear_mipmap, repeat_disable;
uniform float wind = 1.;
varying flat float leaf;

void vertex() {
	leaf = step(1.5,UV.x);
	vec3 relative = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	float phase = relative.x*.371 + relative.y*.23 + relative.z*.49;
	float stem = clamp(.103*VERTEX.y,.0,1.);
	VERTEX.x += .09*wind*(stem*stem+leaf*(1.-UV.y))*sin(phase+TIME*1.54);
	if (leaf>.5) {
		vec3 n = normalize(vec3(VERTEX.x*1.5,2.47,VERTEX.z*1.5));
		NORMAL = normalize(mix(n,vec3(NORMAL.x,abs(NORMAL.y),NORMAL.z),.24));
	}
}

void fragment() {
	vec2 uv = clamp(UV-vec2(2.,.0),vec2(.0),vec2(1.));
	vec4 needles = texture(sprays,uv);
	float cutoff = mix(.33,.214,smoothstep(51.,127.,length(VERTEX)));
	surface_detail(leaf>.5 ? MOSS_MAP : BARK_MAP,UV,VERTEX,.48,-.1*leaf,NORMAL,ROUGHNESS);
	if (leaf>.5 && needles.a<cutoff) {
		discard;
	}
	vec3 tint = leaf>.5 ? vec3(.074,.258,.164) : vec3(.297,.156,.082);
	ALBEDO = tint*(.71+.34*COLOR.g);
}
