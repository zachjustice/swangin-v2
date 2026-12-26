shader_type spatial;
render_mode unshaded, cull_disabled, blend_mix, depth_draw_never, shadows_disabled;

// A broken pressure wave, drawn as short, tapered brush strokes.
instance uniform float age = 1.;
instance uniform bool jump = false;
instance uniform vec3 direction;
varying vec3 tone;
varying float fade;

void vertex() {
	vec3 center = MODELVIEW_MATRIX[3].xyz;
	float t = clamp(age/(jump ? .22 : .172),0.,1.);
	float open = 1.-(1.-t)*(1.-t);
	float u = UV.x;
	float edge = UV.y-.5;
	float angle = VERTEX.x;
	float size = VERTEX.y;
	float arc = step(.5,VERTEX.z);
	float echo = step(1.5,VERTEX.z);
	float width = size*(1.-.74*t);
	float weight = 1.-smoothstep(.05,.61+.39*size,t);
	if (jump) {
		// Lift comes from the boots. Send both halves away from that footprint.
		float s = sign(cos(angle+.42));
		float height = sin(angle+.42);
		float reach = .66*size*u;
		float spread = .13+open*.52+.12*echo;
		center.x += s*(spread+reach+(1.-arc)*(.36+.44*open));
		center.y += -.25*open + height*.115 + reach*(reach-.31)*(.72+.24*height);
		center.y += edge*mix(.045,.144,arc)*width-.065*echo;
		weight *= mix(.58,.93,arc);
		tone = mix(vec3(.26,.82,.72),vec3(1.28,1.26,.78),arc*size);
	} else {
		// Fan out on a forward dash and stream behind a lateral one.
		vec2 axis = (VIEW_MATRIX*vec4(direction,0.)).xy;
		angle += mix(-.09*u*u,.95*u*size+.18*open,arc);
		vec2 radial = vec2(cos(angle),sin(angle));
		vec2 tangent = vec2(-radial.y,radial.x);
		float radius = .59+.13*sin(2.*angle)+(.53+.49*size)*open;
		radius += (1.-arc)*(.14+.86*u)*size;
		radius += arc*(.28*u+.09+edge*.153*width)-.17*echo;
		vec2 fan = radial*radius+(1.-arc)*tangent*(.083*width*edge);
		fan -= axis*(.48*dot(axis,fan)+.34+.61*open+(1.-arc)*u*size);
		center.xy += fan*vec2(1.,1.08);
		tone = mix(vec3(1.51,.42,.063),vec3(1.86,1.38,.69),size*.91);
	}
	// Leave the figure in front of the strokes. Clear a space for the reticle.
	center.z -= .36;
	fade = weight*smoothstep(1.31,3.95,-center.z);
	fade *= smoothstep(.035,.11,length(center.xy)/max(.1,-center.z));
	POSITION = PROJECTION_MATRIX*vec4(center,1.);
}

void fragment() {
	float taper = min(UV.x*4.,(1.-UV.x)*1.32);
	float cross_section = abs(2.*UV.y-1.);
	float shape = 1.-smoothstep(.73*taper,.14+taper,cross_section);
	ALBEDO = mix(tone,vec3(.018,.048,.041),smoothstep(.44*taper,.09+.86*taper,cross_section));
	ALPHA = fade*shape;
}
