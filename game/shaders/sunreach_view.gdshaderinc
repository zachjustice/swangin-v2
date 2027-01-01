instance uniform bool part_for_camera = true;
uniform vec3 climber = vec3(0.,0.,1.);
uniform vec3 palm;
uniform vec3 cable;
uniform vec3 slack;

vec2 fork_gust(vec3 p, vec2 plane, float time) {
	vec3 reach = (p-vec3(3.,16.,-18.))/vec3(32.,26.,43.);
	float exposed = 1.-smoothstep(.48,1.15,dot(reach,reach));
	float crest = smoothstep(.38,.98,sin(dot(plane,vec2(.19,.073))-time*1.71));
	return vec2(.34,.13)*crest*exposed;
}

float part_shoots(vec3 view, vec3 up) {
	if (!part_for_camera || climber.z>-.45 || view.z<climber.z-2.9) {
		return .0;
	}
	vec3 delta = view-climber*clamp(dot(view,climber)/dot(climber,climber),.0,1.);
	float near = 1.-smoothstep(.31,3.21,length(delta));
	return near*(smoothstep(-.64,.23,dot(delta,up))*2.07-.95);
}

bool in_the_way(vec3 view, vec2 pixel, float radius) {
	if (climber.z>-.45 || view.z<min(climber.z,palm.z+cable.z)-1.9) {
		return false;
	}
	float along = clamp(view.z/climber.z,0.,1.);
	vec2 offset = view.xy-climber.xy*along;
	offset.y -= .11*along;
	float edge = length(offset*vec2(1.27,.73))-(.76+.31*along);
	float cut = max(edge,climber.z-view.z-1.);
	float depth = -view.z-1.72;
	if (palm.z<-.01) {
		vec3 ray = normalize(view);
		vec3 span = cable-ray*dot(cable,ray);
		float t = clamp(-dot(palm,span)/max(.0001,dot(span,span)),0.,1.);
		vec3 point = palm+cable*t-slack*sin(PI*t);
		vec3 delta = point-ray*max(dot(point,ray),dot(view,ray));
		float gap = length(delta)-(.13+.032*min(6.,-view.z))*radius;
		cut = min(cut,gap);
	}
	float pattern = fract(52.982*fract(dot(pixel,vec2(.06711056,.00583715))));
	return min(cut,depth)<.35*radius*pattern;
}
