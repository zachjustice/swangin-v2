shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

// Soften depth intersections so mist between strata wraps continuously around branches.
uniform sampler2D vapor : filter_linear_mipmap, repeat_disable;
uniform sampler2D depth : hint_depth_texture, filter_nearest, repeat_disable;
uniform vec3 mist = vec3(.51,.68,.8);
uniform float breeze = 1.;
varying flat vec4 seed;
varying float reach;

void vertex() {
	seed = INSTANCE_CUSTOM;
	vec3 half_scale = vec3(length(MODEL_MATRIX[0].xyz),length(MODEL_MATRIX[1].xyz),1.);
	mat4 orient = mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	MODELVIEW_MATRIX = VIEW_MATRIX*orient;
	VERTEX *= half_scale;
	VERTEX.x += sin(seed.x*16.+TIME*.078*breeze)*5.;
	VERTEX.y += sin(seed.y*11.+TIME*.13*breeze)*1.68;
	reach = smoothstep(5.,22.,-MODELVIEW_MATRIX[3].z);
}

void fragment() {
	vec2 r = 2.*UV-1.;
	float envelope = 1.-smoothstep(.01,.99,dot(r,r));
	float clock = TIME*breeze;
	vec2 drift = vec2(sin(clock*.092+seed.x*6.2),sin(clock*.06+seed.y*6.1));
	vec2 shape = (.12+.235*seed.xy)+UV*vec2(.5,.368)+drift*.078;
	float mass = texture(vapor,shape).r;
	float whorl = texture(vapor,.104+UV.yx*.71-drift*.075).r;
	float amount = smoothstep(.27,.81,mass*.83+whorl*.31);
	float sampled = textureLod(depth,SCREEN_UV,.0).x;
	vec4 pos = INV_PROJECTION_MATRIX*vec4(SCREEN_UV*2.-1.,sampled,1.);
	float fade = smoothstep(.0,8.,VERTEX.z-pos.z/max(.00001,pos.w));
	ALBEDO = mist * (.71+whorl*.39+seed.z*.18);
	ALPHA = fade*reach*envelope*amount*seed.w;
}
