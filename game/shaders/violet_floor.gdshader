shader_type spatial;
render_mode cull_disabled, fog_disabled, diffuse_burley, specular_schlick_ggx;

#include "res://shaders/violet_light.gdshaderinc"
#include "res://shaders/violet_wind.gdshaderinc"

instance uniform float extent = 41.;
uniform sampler2D moss : filter_linear_mipmap, repeat_enable;
uniform sampler2D leaf_skin : filter_linear_mipmap, repeat_disable;
varying vec3 dye;
varying vec4 veil;
varying flat float age;

void vertex() {
	vec3 origin = MODEL_MATRIX[3].xyz;
	float d = distance(origin,CAMERA_POSITION_WORLD);
	float kind = floor(UV.x);
	age = fract(dot(origin,vec3(1.32,3.08,2.57)));
	float gain = 1.-smoothstep(.69*extent,extent,d);
	VERTEX *= gain;

	vec3 world = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	float flex = .0;
	if (VERTEX.y<.0 && (kind==6. || kind==8. || kind==.0)) {
		flex = .027*VERTEX.y*VERTEX.y;
	} else if (kind<3.5) {
		flex = COLOR.a*.017;
	}
	vec3 push = breeze(origin,TIME)*flex*gain;
	VERTEX += transpose(mat3(MODEL_MATRIX))*push;

	dye = COLOR.rgb*(.62+.74*age);
	veil = reach_haze(world,world-CAMERA_POSITION_WORLD);
}

void fragment() {
	vec3 world = (INV_VIEW_MATRIX*vec4(VERTEX,1.)).xyz;
	float sun = reach_dapple(world);
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
	vec3 base = dye*(.53+.61*sun);
	if ((UV.x>5. && UV.x<6.) || UV.x<1.) {
		vec2 uv = vec2(fract(UV.x),UV.y);
		vec4 detail = texture(leaf_skin,vec2(.515625,.015625)+.46875*uv);
		bool dry = UV.x>5.;
		base *= .37+1.22*detail.b;
		base *= dry ? mix(vec3(.55,.49,.36),vec3(.81,.9,.79),age) : vec3(.77,1.,.68);
		float rim = 1.-abs(dot(NORMAL,VIEW));
		base += vec3(.064,.077,.083)*rim*rim*detail.a*sun;
	}
	if (UV.x>7. && UV.x<8.) {
		vec3 growth = texture(moss,UV*.59+vec2(age)).rgb;
		base *= vec3(.79,.47,.45)*growth*growth*1.83;
	}
	float cover = step(7.,UV.x)*(1.-step(8.,UV.x));
	ALBEDO = base*(1.-veil.a);
	ROUGHNESS = mix(.51,.91,cover);
	SPECULAR = (.09+.19*sun)*(1.-.86*cover);
	EMISSION = mix(base*vec3(.21,.23,.12),veil.rgb,veil.a);
}
