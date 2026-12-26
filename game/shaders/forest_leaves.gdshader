shader_type spatial;
render_mode cull_disabled, vertex_lighting, diffuse_lambert_wrap, specular_disabled, alpha_to_coverage;
#include "res://shaders/forest_wind.gdshaderinc"
uniform sampler2D spray : source_color, filter_linear_mipmap, repeat_disable;
uniform vec3 incident = vec3(.418,.616,-.668);
uniform vec3 solar_color = vec3(1.,.76,.44);
uniform float wind = 1.0;
// Centre per metre of depth, far range and inverse width of the clearing.
uniform vec4 sightline = vec4(.162,.171,7.2,1.);
varying vec3 paint;

void vertex() {
	vec3 branch = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	float t = TIME*wind;
	float gust = sin(dot(branch,vec3(.67,.41,.37)) + t*1.27);
	float flutter = sin(dot(branch,vec3(1.3,1.7,.98)) - t*2.17);
	VERTEX += (twig_bend(branch,TIME) + vec3(.081*gust, .057*flutter, .042*gust)*COLOR.a) * wind;
	NORMAL = normalize(NORMAL+vec3(.058*gust,.079*flutter,.041*gust)*COLOR.a*wind);
	float exposure = smoothstep(.08,.67,COLOR.g+.19*NORMAL.y);
	float warm = smoothstep(.39,.78,COLOR.r+.13*NORMAL.y);
	vec3 leaf = mix(vec3(.029,.164,.122),vec3(.196,.49,.191),exposure);
	leaf += vec3(.244,.047,-.106)*warm;
	paint = leaf * (.22+.11*solar_color*max(dot(incident,NORMAL),.0));
}

void fragment() {
	// Round, scalloped masses define the crown. Use a coarse mask for gaps
	// between clusters rather than drawing every individual leaf.
	vec2 p = UV-.5;
	float radius = length(p*vec2(1.07,1.));
	float lobe = cos(atan(p.x,p.y)*7.);
	float edge = .417 + lobe*.041 + .12*(textureLod(spray,UV,5.).a-.5);
	float aa = max(.001,fwidth(radius));
	float cover = 1.-smoothstep(edge-aa,edge+aa,radius);
	// Fade edge-on cards before their mip forms a bright needle between leaves.
	vec3 plane = normalize(cross(dFdx(VERTEX),dFdy(VERTEX)));
	float coverage = smoothstep(.013,.16,abs(dot(plane,VIEW)));
	// Dither at the lens and in the shoulder cone. Stable screen coordinates prevent popping.
	float z = -VERTEX.z;
	if (z<sightline.z && PROJECTION_MATRIX[3][3]<.5) {
		vec2 offset = VERTEX.xy+z*sightline.xy;
		float distance_to_actor = length(offset)*sightline.w;
		float actor = (1.-smoothstep(.91+.034*z,1.77+.083*z,distance_to_actor))
			* (1.-smoothstep(-2.34,.0,z-sightline.z));
		float visibility = smoothstep(.82,2.38,z)*(1.-actor);
		float noise = fract(52.982*fract(dot(FRAGCOORD.xy,vec2(.06711056,.00583715))));
		coverage *= smoothstep(-.21,.21,visibility-mix(.21,.79,noise));
	}
	ALPHA = cover*coverage;
	ALPHA_SCISSOR_THRESHOLD = .45;
	ALPHA_ANTIALIASING_EDGE = .185;
	ALPHA_TEXTURE_COORDINATE = UV*vec2(textureSize(spray,0));
	ALBEDO = max(vec3(.0),paint*2.2);
	EMISSION = max(vec3(.0),paint);
}
