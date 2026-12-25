shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, fog_disabled;
instance uniform float flare = 1.;
instance uniform float radius = 1.;
instance uniform float phase;
void vertex() {
	vec4 p = MODELVIEW_MATRIX * vec4(0.,0.,0.,1.);
	float angle = phase + TIME*.6;
	vec2 uv = mat2(vec2(cos(angle),sin(angle)),vec2(-sin(angle),cos(angle)))*VERTEX.xy;
	p.xy += uv*radius;
	POSITION = PROJECTION_MATRIX*p;
}

void fragment() {
	vec2 coord = abs(UV * 2.-1.);
	float glow = 1.-smoothstep(0.,.96,length(coord));
	float lance = max(0.,1.-length(coord*vec2(1.12,15.)));
	float light = glow*glow*glow;
	ALBEDO = vec3(1.,.66,.28)*light*.93+vec3(1.41,1.13,.87)*lance*1.24;
	ALPHA = flare;
}
