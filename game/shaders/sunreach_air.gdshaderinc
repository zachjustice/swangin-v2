vec3 air(vec3 ray, float glow) {
	float day = smoothstep(-.07,.5,ray.y);
	vec3 high = mix(vec3(.012,.15,.89),vec3(.012,.056,.39),smoothstep(.23,.93,ray.y));
	vec3 mist = mix(vec3(.083,.20,.85),vec3(.097,.364,1.18),smoothstep(-.21,.01,ray.y));
	vec3 zenith = mix(mist,high,day);
	zenith += vec3(.32,.084,.032)*pow(glow,5.7);
	vec3 light = mix(zenith,vec3(1.4,.64,.73),pow(glow,10.)*.91);
	light += vec3(1.91,1.,.29)*(pow(glow,49.)*.71+pow(glow,224.)*1.83);
	return light;
}

vec3 cloud_color(vec3 point, vec3 camera, vec2 location, sampler2D weather, vec3 light_axis) {
	vec3 view = point-camera;
	vec3 ray = normalize(view);
	float gap = length(view);
	float glow = max(.0,dot(ray,light_axis));
	vec4 bank = texture(weather,location,.94);
	float accent = texture(weather,location*7.1).a;
	float key = bank.g*.76+bank.b*.56+.52*bank.r+.09*(accent-.53);
	float back = pow(glow,4.);
	float bright = smoothstep(.55,1.50,key);
	float crown = smoothstep(.28,.63,bank.r);
	vec3 shade = mix(vec3(.065,.14,.63),vec3(.142,.268,.83),crown);
	shade += vec3(.19,.07,.054)*back;
	vec3 pearl = mix(vec3(1.20,1.03,1.49),vec3(2.47,1.21,1.08),glow);
	vec3 cloud = mix(shade,pearl,bright*bright*.74);
	cloud += vec3(.61,.31,.09)*smoothstep(1.21,1.43,key);
	vec3 distance_color = air(ray,glow);
	float fog = .23+smoothstep(95.,490.,gap)*.51;
	return mix(cloud,distance_color,max(fog,smoothstep(490.,800.,gap)));
}
