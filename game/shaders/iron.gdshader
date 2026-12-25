shader_type spatial;
render_mode cull_disabled, specular_disabled;
#include "res://shaders/sunlit.gdshaderinc"

uniform float wind = 1.;
uniform vec3 mineral : source_color = vec3(.25,.86,.69);
uniform float surge = .0;
instance uniform float phase = .0;
instance uniform float hemp = .0;
varying flat float kind;

void vertex() {
	kind = hemp>.0 ? 5. : round(UV.x);
	float t = TIME*wind+phase;
	if (kind == 2.) {
		float flap = t*3.47 - UV.y*6.3;
		VERTEX.z += UV.y*(.17*sin(flap)+.057*sin(flap*2.31));
		VERTEX.x += UV.y*.11*cos(flap*.54);
		VERTEX.y += UV.y*(.061*cos(flap)+.074);
		NORMAL.z -= .31*UV.y*cos(flap);
	} else if (kind == 4.) {
		float a = t*.36 + .14*sin(t*.67) + .48;
		mat2 axle = mat2(vec2(cos(a),sin(a)), vec2(-sin(a),cos(a)));
		VERTEX.xz = axle*VERTEX.xz;
		NORMAL.xz = axle*NORMAL.xz;
	} else if (kind == 3.) {
		VERTEX.y += .051*sin(t*1.4);
	}
	NORMAL = normalize(NORMAL);
}

void fragment() {
	vec3 ink = vec3(.044,.093,.105);
	vec3 honey = vec3(.97,.484,.086);
	vec3 pigment = clamp(COLOR.rgb, vec3(.0), vec3(1.));
	if (kind == 5.) {
		ALBEDO = vec3(.40,.201,.096);
	} else if (kind == 3.) {
		float facet = step(.46,pigment.r);
		ALBEDO = mix(mineral,vec3(.61,1.,.84),facet);
		EMISSION = mineral * (.53 + surge*1.25);
	} else if (kind == 2.) {
		ALBEDO = mix(vec3(.93,.121,.061),vec3(1.,.74,.38),step(.84,UV.y));
		EMISSION = ALBEDO * .25;
	} else if (kind == 1. || kind >= 4.) {
		// Golden loops and banding contrast with deep blue iron.
		float luster = smoothstep(.39,.48,NORMAL.y);
		vec3 brass = mix(honey, vec3(1.,.75,.26), luster);
		ALBEDO = (kind == 1. || kind == 6. || kind == 9.) ? brass : ink;
		EMISSION = ALBEDO * .23 + mineral * .24 * surge;
	} else {
		ALBEDO = mix(pigment, vec3(.71,.375,.146),.7);
	}
}
