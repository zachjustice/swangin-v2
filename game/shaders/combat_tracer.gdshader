shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

instance uniform float progress;
varying float along;
varying float path_length;

void vertex() {
	vec3 start = MODELVIEW_MATRIX[3].xyz;
	vec3 ray = -MODELVIEW_MATRIX[2].xyz;
	path_length = length(ray);
	along = -VERTEX.z;
	vec3 center = start + ray*along;
	vec2 screen = ray.xy*(-start.z) + start.xy*ray.z;
	vec2 side = vec2(-screen.y,screen.x) + vec2(.000001,0.);
	side *= inversesqrt(max(1.e-16,dot(side,side)));
	float pixel = 2.*abs(center.z)/(abs(PROJECTION_MATRIX[1][1])*VIEWPORT_SIZE.y);
	float width = max(.019,5.8*pixel);
	center.xy += side*(UV.x*2.-1.)*width;
	POSITION = PROJECTION_MATRIX*vec4(center,1.);
}

void fragment() {
	float r = abs(UV.x*2.-1.);
	float d = along*path_length;
	float head = min((.31+1.06*progress)*path_length,4.+128.*progress*progress*progress);
	float reach = max(.04,min(path_length*.41,3.7+9.1*progress));
	float hot = smoothstep(head-reach,head,d)*(1.-smoothstep(head,head+.075*reach,d));
	float wake = smoothstep(head-1.98*reach,head,d)*(1.-smoothstep(head,head+.17*reach,d));
	float tail = smoothstep(0.,min(path_length*.25,.8),d);
	float end = 1.-smoothstep(.95,1.,along);
	float core = 1.-smoothstep(.05,.29,r);
	float haze = pow(max(0.,1.-r),2.7);
	ALBEDO = vec3(4.75,2.87,1.18)*core+vec3(3.18,.55,.05)*haze;
	ALPHA = (.91*hot+.4*wake)*tail*end*(1.-smoothstep(.37,1.,progress));
}
