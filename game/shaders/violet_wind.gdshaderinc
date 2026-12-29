vec3 breeze(vec3 at, float time) {
	float phase = dot(at,vec3(.082,.039,.065));
	float swell = sin(phase-.89*time)+.39*sin(phase*1.73-.52*time);
	return vec3(.69+.48*swell,.12*cos(.97*time+phase),.23+.32*sin(.69*time-phase));
}
