#include "res://shaders/sunreach_air.gdshaderinc"

uniform sampler2D breakers : filter_linear_mipmap, repeat_enable;

vec4 canopy_haze(vec3 p, vec3 eye, vec3 sun, float wind) {
	vec3 line = p-eye;
	float meters = max(.01,length(line));
	vec3 ray = line/meters;
	float towards = max(.0,dot(ray,sun));
	float forward = pow(towards,5.);
	float fade = max(.0,meters-10.)*.00457;
	float depth = 1.-exp2(-fade*(.56+.87*smoothstep(10.,93.,meters)));
	vec3 blue = mix(vec3(.066,.165,.575),vec3(.216,.328,.76),smoothstep(-.09,.52,ray.y));
	vec3 blush = mix(vec3(.326,.227,.397),vec3(.86,.434,.368),forward);
	vec3 veil = mix(blue,blush,forward);
	if (p.y< -26.) {
		vec2 offset = vec2(.00053,.00021)*wind;
		vec2 loc = p.xz/660.+offset;
		vec4 sea = textureLod(breakers,loc,3.);
		float lower = smoothstep(26.,68.,-p.y+10.*(sea.a-.52)+6.*(sea.r-.41));
		float dy = min(-.081,ray.y);
		vec3 spot = eye+ray*clamp((sea.r*25.-82.-eye.y)/dy,meters,meters+81.);
		vec3 surface = cloud_color(spot,eye,spot.xz/660.+offset,breakers,sun);
		float mist = 1.-(1.-lower)*(1.-depth);
		vec3 vapor = mix(surface,vec3(.297,.364,.89)+forward*vec3(.38,.14,.086),1.-lower);
		veil = mix(veil,vapor,lower/max(.001,mist));
		depth = mist;
	}
	return vec4(veil,depth);
}
