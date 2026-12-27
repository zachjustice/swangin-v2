uniform vec4 cut_plane = vec4(0.);
instance uniform bool shelter = false;
instance uniform float pole_fade = 0.;

float cutaway(float side) {
	return smoothstep(.024,.226,side);
}
