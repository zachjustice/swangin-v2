shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx, cull_disabled;
#include "res://shaders/surface.gdshaderinc"
#include "res://shaders/forest_wind.gdshaderinc"
uniform sampler2D spray : source_color, filter_linear_mipmap, repeat_disable;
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
	paint = leaf;
}

void fragment() {
	// Coverage-preserving mips keep the canopy dense at a distance. The
	// same cutout shadows the ground and shows sky between nearby leaves.
	vec4 leaves = texture(spray,UV,.28);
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
	ALPHA = leaves.a*coverage;
	ALPHA_SCISSOR_THRESHOLD = .45;
	ALBEDO = max(vec3(.0),paint)*(.44+.85*leaves.g) + .33*leaves.rgb;
	BACKLIGHT = ALBEDO * vec3(.48,.57,.21);
	surface_detail(MOSS_MAP,UV,VERTEX,.39,-.16,NORMAL,ROUGHNESS);
}
