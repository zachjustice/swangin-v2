// Apply the same world-space gust to twig tips and leaves so they move together.
vec3 twig_bend(vec3 world, float time) {
	float phase = dot(world,vec3(.37,.21,.23));
	float sway = .66 * sin(phase+time*1.41) + .34 * sin(phase*1.7-time*.77);
	return vec3(.067,.019,.039)*sway;
}
