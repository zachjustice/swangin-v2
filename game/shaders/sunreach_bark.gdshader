shader_type spatial;
render_mode fog_disabled, ambient_light_disabled, specular_disabled;

#include "res://shaders/sunreach_view.gdshaderinc"
#include "res://shaders/sunreach_haze.gdshaderinc"

uniform bool clay = false;
uniform bool brush = false;
uniform vec3 sun;
uniform sampler2D plates : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D sprays : filter_linear_mipmap, repeat_enable;
uniform float breeze;

varying vec3 world;
varying vec2 dapple;
varying float collar;
varying vec3 direct;
varying float shift;
varying float glaze;

void vertex() {
	if (brush && PROJECTION_MATRIX[3][3]<.5) {
		VERTEX.y += part_shoots((MODELVIEW_MATRIX*vec4(VERTEX,1.)).xyz,VIEW_MATRIX[1].xyz);
	}
	world = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	if (!brush) {
		vec3 joint = (world-vec3(-12.,31.,1.))/vec3(6.,5.,9.);
		collar = 1.-smoothstep(.12,1.,dot(joint,joint));
		UV.x += collar*(.14*joint.z+.045*joint.y);
		vec2 plane = world.xz-world.y*(sun.xz/sun.y);
		dapple = plane-fork_gust(world,plane,breeze);
	}
}

float flecks(vec2 plane, float height) {
	vec2 sway = sin(plane*.72+vec2(.79,.53)*breeze)*.006;
	vec2 a = plane*.039+sway;
	vec2 b = vec2(plane.x*.71-plane.y*.71,plane.x*.71+plane.y*.71)*.056-.63*sway;
	float high = textureLod(sprays,a,4.67).a;
	float low = textureLod(sprays,b,3.73).a;
	float shade = smoothstep(.42,.81,high*.902+low*.673);
	return shade*(1.-smoothstep(31.,65.,height));
}

void fragment() {
	if (brush && PROJECTION_MATRIX[3][3]<.5 && in_the_way(VERTEX,FRAGCOORD.xy,.61)) {
		discard;
	}
	vec3 n = normalize(mat3(INV_VIEW_MATRIX)*NORMAL);
	float sky = n.y*.5+.5;
	float ao = brush ? 1. : COLOR.r;
	float longlight = smoothstep(-.61,.64,dot(n,sun));
	float facing = clamp(dot(NORMAL,VIEW),.0,1.);
	float rim = pow(1.-facing,3.);
	float glow = .0;
	shift = .0;
	glaze = .0;
	direct = vec3(1.);
	if (clay) {
		ALBEDO = vec3(.56,.512,.465)*(.45+.55*ao);
		EMISSION = ALBEDO*vec3(.284,.34,.54)*(.61+.39*sky);
	} else {
		float value = .46;
		float turf = .0;
		float ridge = .0;
		float moss = .0;
		float leaves = .0;
		if (!brush) {
			vec2 field = vec2(world.x+.62*world.z,world.y+.47*world.z);
			vec4 macro = texture(plates,field*.037);
			vec4 cuts = texture(plates,UV,.61);
			vec4 fine = texture(plates,UV*vec2(3.51,2.82)+.212);
			float coat = COLOR.g*(.62+.38*COLOR.b);
			value = mix(.43,.68*cuts.r+.21*cuts.g+.11*fine.r,coat);
			value += .56*(macro.a-.5);
			ridge = (cuts.b-.5)*coat;
			float tuft = texture(plates,field*.259).a;
			float bank = sky+.32*(1.-ao)+.58*(macro.a-.5)+.28*(tuft-.5)+.21*(cuts.a-.5);
			bank -= .17*smoothstep(.78,1.,sky);
			bank += collar*(.38*(1.-ao)-.11*smoothstep(.86,.99,sky));
			moss = smoothstep(1.012,1.077,bank);
			turf = .41*tuft+.27*macro.g+.32*fine.g;
			leaves = flecks(dapple,world.y)*smoothstep(.13,.41,dot(n,sun));
			vec2 drift = vec2(world.x+.48*world.y,.86*world.z+.43*world.y);
			float pattern = texture(breakers,drift*.018+sin(breeze*.69+world.zx*.113)*.003).a;
			float window = smoothstep(.55,.69,.76*pattern+.24*macro.a+.14*cuts.g);
			glow = window*smoothstep(.29,.68,sky)*(.44+.74*sky);
		}
		float honey = smoothstep(.19,.75,value);
		float facet = smoothstep(.44,.59,value+.12*ridge);
		float groove = 1.-smoothstep(.045,.23,value);
		vec3 night = vec3(.011,.008,.037);
		vec3 plum = vec3(.081,.024,.039);
		vec3 shade = mix(night,plum,clamp(.04+.27*sky+.18*honey+.41*longlight,.0,1.));
		shade += vec3(.011,.004,.004)*facet+vec3(.013,.017,.047)*rim;
		shade *= (.84+.34*value)*(1.-.24*groove);
		vec3 warm = mix(vec3(.43,.074,.009),vec3(.89,.225,.021),honey);
		warm += vec3(.095,.058,.023)*facet+ridge*vec3(.15,.068,.013);
		warm *= (1.-.30*groove);
		vec3 fern = mix(vec3(.014,.047,.039),vec3(.077,.135,.036),turf);
		vec3 gold = mix(vec3(.135,.258,.031),vec3(.857,.843,.087),smoothstep(.30,.68,turf));
		shift = .139*(value-.46)+.067*ridge;
		glaze = (.36+.64*honey)*rim*(brush?.13:1.);
		float shelter = .29+.71*ao;
		direct = mix(warm,gold,moss)*shelter*(1.-.84*leaves);
		ALBEDO = vec3(1.);
		float clear = smoothstep(.19,.52,sky+.53*longlight);
		float bounce = (.18+.82*longlight)*clear*(.43+glow);
		EMISSION = (mix(shade,fern,moss)+vec3(.168,.039,.005)*glow*clear*(.19+.81*longlight))*shelter;
		EMISSION += vec3(.097,.026,.004)*rim*bounce;
	}
	vec4 fog = canopy_haze(world,CAMERA_POSITION_WORLD,sun,breeze);
	ALBEDO *= 1.-fog.w;
	EMISSION = mix(EMISSION,fog.xyz,fog.w);
}

void light() {
	float d = dot(NORMAL,LIGHT);
	if (clay) {
		DIFFUSE_LIGHT += max(.0,d)*ATTENUATION*LIGHT_COLOR/PI;
	} else if (LIGHT_IS_DIRECTIONAL) {
		float day = smoothstep(.097,.208,d+shift);
		float middle = smoothstep(.45,.588,d+shift);
		float bright = smoothstep(.70,.81,d+shift);
		float lightness = day*(.36+.21*d+.3*middle+.34*bright);
		float band = mix(ATTENUATION,smoothstep(.34,.74,ATTENUATION),.56);
		vec3 bounced = vec3(.053,.013,.003)*smoothstep(-.067,.77,d);
		vec3 shine = vec3(1.19,.62,.129)*glaze*day;
		DIFFUSE_LIGHT += bounced + band*(lightness*direct+shine+vec3(.22,.097,.025)*bright);
	}
}
