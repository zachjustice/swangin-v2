vec3 braided_fiber(vec2 coords, float tint) {
	float twist = 3.0*coords.x + 9.48*coords.y;
	float wave = abs(fract(twist) - .5);
	float seam = smoothstep(.23,.5,wave);
	float fade = smoothstep(.1,.9,fwidth(twist));
	float fibers = sin((twist+.057*cos(coords.y*13.))*31.4159);
	vec3 strand = mix(vec3(.34,.201,.091),vec3(.083,.044,.019),seam*(1.-fade)+.34*fade);
	strand *= tint * tint * (1.0 + .12*fibers*(1.-fade));
	return strand;
}
