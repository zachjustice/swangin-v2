// Part nearby plants and cloth at the centre of the shoulder view. Preserve the edges.
uniform vec3 climber = vec3(0.,0.,1.);

bool covers_climber(vec3 p, vec2 pixel) {
	if (climber.z>-.45 || p.z<climber.z-.61) {
		return false;
	}
	float depth = max(.0,-p.z);
	float along = clamp(p.z/climber.z,0.,1.);
	vec2 offset = (p.xy-climber.xy*along)*vec2(1.12,.78);
	float radius = .33+.59*along;
	float mask = 1.-smoothstep(radius,radius+.32,length(offset));
	mask *= smoothstep(-.61,-.22,p.z-climber.z);
	mask = max(mask,1.-smoothstep(.32,1.04,depth));
	float noise = fract(52.982*fract(dot(pixel,vec2(.06711056,.00583715))));
	return mask>noise;
}
