shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

instance uniform vec3 span;
instance uniform float contact;
instance uniform float strength;
varying float distance_along;

void vertex() {
	vec3 start = MODELVIEW_MATRIX[3].xyz;
	vec3 ray = mat3(VIEW_MATRIX)*span;
	float t = mix(UV.y, UV2.y, UV2.x);
	vec3 center = start + ray*t;
	vec2 screen = ray.xy*(-start.z) + start.xy*ray.z;
	vec2 side = vec2(-screen.y,screen.x) + vec2(.000001,0.);
	side *= inversesqrt(max(1.e-16,dot(side,side)));
	float pixel = 2.*abs(center.z)/(abs(PROJECTION_MATRIX[1][1])*VIEWPORT_SIZE.y);
	float coverage = max(.068,5.2*pixel);
	vec2 corner = UV*2.-1.;
	if (UV2.x>.5) {
		float radius = max(.109,4.1*pixel);
		float flare = mix(1.,contact,UV2.y);
		center.xy += corner*radius*flare*vec2(1.29,.92);
		center.z += .018;
	} else {
		center.xy += side*corner.x*coverage;
	}
	POSITION = PROJECTION_MATRIX*vec4(center,1.);
	distance_along = t*length(ray);
}

void fragment() {
	vec2 q = UV*2.-1.;
	float r = abs(q.x);
	float pulse = .88+.12*cos(distance_along*18.-TIME*93.);
	float core = 1.-smoothstep(.066,.205,r);
	float haze = pow(max(0.,1.-r),3.);
	vec3 glow = vec3(.57,1.75,1.93)*core + vec3(.04,.68,.95)*haze;
	if (UV2.x>.5) {
		float radius = length(q);
		float point = 1.-smoothstep(.03,.23,radius);
		float rim = exp(-13.*dot(q,q));
		float spikes = max(0.,1.-length(q*vec2(1.,11.)));
		glow = vec3(.1,.85,1.38)*(rim+.47*spikes)+vec3(2.,2.9,3.)*point;
	}
	ALBEDO = glow;
	ALPHA = pulse*strength;
}
