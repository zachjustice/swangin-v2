shader_type sky;

uniform vec3 sun;
uniform sampler2D cloud : filter_linear_mipmap, repeat_enable;

void sky() {
	vec3 d = EYEDIR;
	float height = smoothstep(-.08,.92,d.y);
	float low = 1.-smoothstep(-.77,-.02,d.y);
	vec3 air = mix(vec3(.317,.568,.736),vec3(.131,.356,.667),height);
	vec2 plane = d.xz/(.53+max(.0,d.y));
	float bank = textureLod(cloud,plane*.23,2.6).r;
	vec3 curl = textureLod(cloud,plane*.56+bank*.15,1.13).rgb;
	float veil = smoothstep(.4,.68,bank*.68+curl.r*.32);
	vec3 silver = vec3(.96,1.15,1.27);
	air = mix(air,silver,(.37+.63*height)*veil*(.63+.67*curl.g));
	air = mix(air,vec3(.061,.152,.183),low);
	float angle = distance(d,sun);
	float halo = exp2(-3.46*angle)+1.34*exp2(-24.*angle);
	air += vec3(1.77,1.08,.49)*halo;
	if (AT_CUBEMAP_PASS) {
		float leaves = textureLod(cloud,d.xz*.52+vec2(.75,.31)*d.y,2.6).b;
		float open = smoothstep(-.08,.81,d.y)*smoothstep(.27,.68,leaves);
		air = mix(vec3(.035,.065,.048),air,.065+.92*open);
	} else {
		float disc = 1.-smoothstep(.0044,.0061,angle);
		air += vec3(19.,14.,8.)*disc;
	}
	COLOR = air;
}
