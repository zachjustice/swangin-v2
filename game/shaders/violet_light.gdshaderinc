const vec3 REACH_SUN = normalize(vec3(-.49,.8,-.42));
uniform sampler2D shade_map : filter_linear_mipmap, repeat_enable;

vec2 reach_plane(vec3 world) {
	return world.xz-world.y*(REACH_SUN.xz/REACH_SUN.y);
}

float reach_dapple(vec3 world) {
	vec2 p = reach_plane(world);
	vec2 crossed = mat2(vec2(.8,.6),vec2(.6,-.8))*p;
	float high = textureLod(shade_map,p*.036+vec2(.36,.62),5.2).a;
	float low = textureLod(shade_map,crossed*.201+vec2(.41,.28),2.86).a;
	float window = 1.-smoothstep(2.,10.,length(p+vec2(6.,3.)));
	return 1.-smoothstep(.097,1.09,(high*.89+low*.83)*(1.-.76*window));
}

vec4 reach_haze(vec3 world, vec3 eye) {
	float span = max(1.,length(eye));
	vec3 ray = eye/span;
	float high = smoothstep(.01,.9,ray.y);
	float low = smoothstep(13.,136.,-world.y);
	float slant = max(.0,dot(REACH_SUN,ray));
	float forward = slant*slant*slant*slant;
	vec3 sky = mix(vec3(.318,.539,.673),vec3(.47,.663,.884),high);
	sky = mix(sky,vec3(.085,.205,.26),low);
	sky += vec3(.41,.28,.138)*forward;
	float thickness = max(.0,span-12.)*(.00555+.00176*low-.0011*high)*mix(.31,1.,smoothstep(26.,104.,span));
	thickness += .45*low*smoothstep(23.,134.,span);
	return vec4(sky,1.-exp2(-thickness));
}
