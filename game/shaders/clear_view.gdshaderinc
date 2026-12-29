uniform vec3 climber = vec3(0.,0.,1.);

bool covers_climber(vec3 p, vec2 pixel, vec2 near_fade, float rim, float grain) {
	if (climber.z>-.45 || p.z<climber.z-.61) {
		return false;
	}
	float depth = max(.0,-p.z);
	float along = clamp(p.z/climber.z,0.,1.);
	vec2 offset = (p.xy-climber.xy*along)*vec2(1.12,.78);
	float radius = .33+.59*along;
	float mask = 1.-smoothstep(radius,radius+rim,length(offset));
	mask *= smoothstep(-.61,-.22,p.z-climber.z);
	mask = max(mask,1.-smoothstep(near_fade.x,near_fade.y,depth));
	float noise = fract(52.982*fract(dot(pixel,vec2(.06711056,.00583715))));
	return mask>mix(.5,noise,grain);
}

bool covers_climber(vec3 p, vec2 pixel, vec2 near_fade) {
	return covers_climber(p,pixel,near_fade,.21,.44);
}

bool covers_climber(vec3 p, vec2 pixel) {
	return covers_climber(p,pixel,vec2(.32,1.04),.32,1.);
}
