shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled;

uniform vec3 path[32];
uniform vec3 fingers[2];
uniform float gain = .0;
uniform float reach = 1.;
varying vec3 tint;
varying float age;

void vertex() {
	// Use wrist samples to curve between segment midpoints. Anchor the ends to the hand.
	int hand = int(round(VERTEX.x));
	int base = hand*16;
	int k = int(floor(VERTEX.y));
	float t = fract(VERTEX.y);
	vec3 a = path[base+max(k-1,0)];
	vec3 b = path[base+k];
	vec3 c = path[base+min(k+1,15)];
	vec3 left = mix(a,b,t);
	vec3 right = mix(b,c,t);
	vec3 curve = (mix(left,right,t)+b)*.5;
	// Follow the posed wrist under the interpolated root. Keep the tail in world space.
	vec3 palm = (MODEL_MATRIX*vec4(fingers[hand],1.)).xyz;
	curve += (palm-path[base])*(1.-smoothstep(.0,.58,UV.y));
	vec3 center = (VIEW_MATRIX*vec4(curve,1.)).xyz;
	vec2 tangent = (VIEW_MATRIX*vec4(right-left,.0)).xy;
	vec2 normal = vec2(-tangent.y,tangent.x);
	normal *= inversesqrt(max(.000001,dot(normal,normal)));
	// Taper each wrist trail to the actual dash start, even on the first tick.
	age = min(1.,UV.y / max(reach,.05));
	float wide = mix(.067,.15,smoothstep(.0,.31,age))*(1.-.91*age*age);
	float curl = sin(age*5.41+VERTEX.x*3.14)*(.068*age);
	center.xy += normal*((UV.x-.5)*wide+curl);
	POSITION = PROJECTION_MATRIX*vec4(center,1.);
	tint = mix(vec3(1.07,.72,.36),vec3(.74,.81,.85),smoothstep(.06,.63,age));
}

void fragment() {
	float tail = (1.-smoothstep(.08,.86,age))*smoothstep(.0,.116,age);
	float offset = UV.x-.5;
	float core = 1.-smoothstep(.0,.175,abs(offset));
	float mist = 1.-smoothstep(.0,.5,abs(offset));
	ALBEDO = tint;
	ALPHA = gain*tail*(.143*core+.12*mist*mist);
}
