shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, fog_disabled, shadows_disabled;

uniform bool blocked;
uniform float radius = .0;

void vertex() {
	// Match the screen scale and depth test of the held path.
	vec3 p = MODELVIEW_MATRIX[3].xyz;
	vec2 extent = vec2(blocked ? 1. : .76, 1.);
	p.xy += VERTEX.xy*extent*(4.*radius)*max(.0,-p.z)/abs(PROJECTION_MATRIX[1][1]);
	POSITION = PROJECTION_MATRIX*vec4(p,1.);
}

void fragment() {
	// An open diamond for a walkable touch, crossed for a collision.
	vec2 q = abs(2.*UV-1.);
	float stroke = abs(q.x+q.y-.76)*.707;
	float aa = max(.04,fwidth(stroke)*.55);
	vec3 tint = blocked ? vec3(1.,.105,.025) : vec3(1.,.66,.12);
	float width = blocked ? .08 : .12;
	ALBEDO = mix(tint,vec3(.045,.019,.012),smoothstep(width-aa,width+aa,stroke));
	ALPHA = 1.-smoothstep(.19-aa,.19+aa,stroke);
	if (blocked) {
		float x = max(abs(q.x-q.y)*.707,length(q)-.33);
		ALBEDO = mix(ALBEDO,vec3(1.,.94,.76),1.-smoothstep(.09-aa,.09+aa,x));
		ALPHA = max(ALPHA,1.-smoothstep(.61,.75,q.x+q.y));
	}
}
