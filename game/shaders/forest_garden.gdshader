shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx, cull_disabled;
#include "res://shaders/surface.gdshaderinc"
#include "res://shaders/forest_dapple.gdshaderinc"
#include "res://shaders/clear_view.gdshaderinc"

uniform float wind = 1.;
instance uniform float palette = 0.;

varying flat float finish;
varying vec3 pigment;

void vertex() {
	finish = floor(UV.x);
	vec3 world = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	float seed = INSTANCE_CUSTOM.r;
	float dry = seed*seed;
	pigment = COLOR.rgb*mix(vec3(.64,.87,.92),vec3(1.21,1.05,.79),dry);
	if (palette == 1.) {
		pigment *= vec3(.77,.93,1.08);
	} else if (palette == 2.) {
		pigment *= vec3(1.14,.91,.86);
	}
	float phase = dot(world.xz,vec2(.77,.37));
	float breeze = .68*sin(TIME*1.73+phase) + .32*sin(TIME*2.61+.42*phase);
	float flutter = sin(TIME*4.48+phase*3.17+seed*6.28);
	float lean = COLOR.a*wind*(.74+.61*seed)*(breeze+.21*flutter);
	// Bend consistently in world space even across rotated clusters.
	vec3 displacement = vec3(.092,-.013*abs(lean),.039)*lean;
	VERTEX += displacement*mat3(MODEL_MATRIX);
	NORMAL.x -= .036*lean;
	NORMAL = normalize(NORMAL);
	sunlight_plane = project_canopy(world+displacement);
}

void fragment() {
	vec3 n = normalize((INV_VIEW_MATRIX*vec4(NORMAL,0.)).xyz);
	surface_detail(MOSS_MAP,UV,VERTEX,.42,finish<=2. ? -.18 : .0,NORMAL,ROUGHNESS);
	if (finish<3.5 && PROJECTION_MATRIX[3][3]<.5 && covers_climber(VERTEX,FRAGCOORD.xy)) {
		discard;
	}
	vec3 plant = clamp(pigment,vec3(.004),vec3(.72,.62,.32));
	if (finish <= 2.) {
		plant = mix(vec3(.029,.15,.096),vec3(.34,.55,.175),smoothstep(.01,.28,plant.g));
	} else if (finish == 4.) {
		plant = vec3(.095,.185,.075);
	}
	ALBEDO = plant;
	EMISSION = plant * solar_color * .12 * dapple(n);
}
