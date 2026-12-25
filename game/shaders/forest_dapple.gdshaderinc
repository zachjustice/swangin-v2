// Project both canopy layers along the same world-space ray so dappled light crosses
// wood and plants seamlessly. Mip level sets softness.
uniform sampler2D shade_map : filter_linear_mipmap, repeat_enable;
uniform vec3 incident = vec3(.418,.616,-.668);
uniform vec3 solar_color = vec3(1.,.76,.44);
varying vec2 sunlight_plane;

vec2 project_canopy(vec3 world) {
	return world.xz - world.y*incident.xz/max(.42,incident.y);
}

float dapple(vec3 world_normal) {
	vec2 p = sunlight_plane;
	vec2 drift = vec2(.011,.016)*sin(TIME*vec2(.74,.51)+p*.43);
	float upper = textureLod(shade_map,p*.143 + vec2(.16,.72) + drift,3.36).a;
	vec2 crossed = vec2(.83*p.x+.55*p.y, .55*p.x-.83*p.y);
	float lower = textureLod(shade_map,crossed*.23 + vec2(.67,.92) - drift,3.08).a;
	float opening = max(0.,1.-.82*upper-.56*lower);
	float facing = max(0.,dot(world_normal,incident));
	return opening*(.13+1.48*facing);
}
