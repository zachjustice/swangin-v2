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
	float coverage = max(.052,4.8*pixel);
	vec2 corner = UV*2.-1.;
	if (UV2.x>.5) {
		float radius = max(.111,6.7*pixel);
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
	float pulse = .93+.07*cos(distance_along*18.-TIME*93.);
	float core = 1.-smoothstep(.06,.23,r);
	float haze = pow(max(0.,1.-r),2.6);
	vec3 glow = vec3(2.15,2.83,3.1)*core + vec3(.016,.46,1.74)*haze*pulse;
	if (UV2.x>.5) {
		float radius = length(q);
		float point = 1.-smoothstep(.1,.29,radius);
		float rim = exp(-9.*dot(q,q));
		float spikes = max(0.,1.-min(length(q*vec2(1.,11.)),length(q*vec2(11.,1.32))));
		glow = vec3(.12,.76,2.12)*(rim+1.25*spikes)+vec3(3.,3.6,4.)*point;
	}
	ALBEDO = glow;
	ALPHA = strength;
}
