shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, fog_disabled;

#include "res://shaders/shelter.gdshaderinc"

uniform float dusk = .0;
instance uniform float phase;
varying float falloff;

void vertex() {
	vec4 p = MODELVIEW_MATRIX[3];
	float d = -p.z;
	// Place the glow just in front of the glass. Depth-test against decks and branches.
	p.z += .184;
	p.xy += VERTEX.xy * (2.38+max(.0,d)*.038);
	POSITION = PROJECTION_MATRIX*p;
	float t = TIME*7.+phase;
	falloff = (.063+.72*dusk)*(.92+.083*sin(t)+.078*sin(t*1.8+.8));
	if (shelter) {
		falloff *= 1.-cutaway(dot(cut_plane,MODEL_MATRIX[3]));
	}
	falloff *= (1.-pole_fade)*smoothstep(.37,1.5,d)*(1.-smoothstep(22.,68.,d));
}

void fragment() {
	float r = length(2.*UV-1.);
	float mist = exp(-5.1*r)*(1.-smoothstep(.62,.99,r));
	ALBEDO = vec3(1.,.299,.052)*mist + vec3(.63,.34,.079)*mist*mist;
	ALPHA = falloff;
}
