shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled;

#include "res://shaders/violet_light.gdshaderinc"

uniform sampler2D foliage : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D cloud : filter_linear_mipmap, repeat_enable;
uniform vec3 waterfall;
varying flat float part;
varying vec3 tint;
varying vec4 haze;
varying vec3 world;

void vertex() {
	part = floor(UV.x+.004);
	world = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	vec3 eye = world-CAMERA_POSITION_WORLD;
	haze = reach_haze(world,eye);
	float depth = length(eye);
	float middle = smoothstep(37.,97.,depth)*(1.-smoothstep(225.,390.,depth));
	haze.a *= 1.-.18*middle*(1.-step(2.5,part));
	float ledge = 1.-smoothstep(26.,76.,length(world-waterfall));
	haze.a *= 1.-ledge*mix(.29,.57,step(2.5,part));
	vec3 n = normalize(MODEL_NORMAL_MATRIX*NORMAL);
	float sun = clamp(dot(n,REACH_SUN),.0,1.);
	float leaf = step(.5,part)*(1.-step(2.5,part));
	float top = smoothstep(.0,.89,UV.y+.17*n.y);
	float age = .5+.5*sin(dot(MODEL_MATRIX[3].xyz,vec3(.091,.21,.52)));
	float lit = .31*top+.69*sun;
	float back = clamp(-dot(n,REACH_SUN),.0,1.);
	vec3 bark = mix(vec3(.013,.022,.019),vec3(.15,.114,.076),sun*sun);
	vec3 shade = mix(vec3(.006,.028,.021),vec3(.034,.091,.042),age);
	vec3 blade = mix(vec3(.079,.172,.031),vec3(.218,.281,.052),age);
	vec3 green = mix(shade,blade,lit*lit);
	green += vec3(.083,.104,.008)*back*top;
	green *= .74+.42*top+COLOR.g;
	green += vec3(.033,.049,.007)*(1.-top);
	green *= 1.-.27*step(1.5,part);
	green *= mix(vec3(1.),vec3(.63,.74,.65),middle);
	green *= 1.+ledge*vec3(.27,.42,.09);
	tint = mix(bark,green,leaf);
	vec2 p = (world.xz+world.y*vec2(.49,.57))*.017;
	float sunbreak = textureLod(cloud,p,4.).g;
	tint *= .49+1.14*smoothstep(.25,.56,sunbreak);
	if (part>2.5) {
		float light = .82*sun+.28*max(.0,n.y);
		vec3 rock = mix(vec3(.012,.024,.032),vec3(.243,.183,.118),light);
		float ledges = smoothstep(-.12,.68,n.y+.28*(sunbreak-.42));
		tint = mix(rock,vec3(.051,.119,.027)*(.51+.84*light),ledges)*UV.y;
		tint *= .59+1.04*smoothstep(.24,.63,sunbreak);
	}
}

void fragment() {
	vec3 surface = tint;
	if (part>1.5 && part<2.5) {
		vec4 spray = texture(foliage,vec2(UV.x-2.,1.-UV.y));
		if (spray.a<.342) {
			discard;
		}
		surface *= .51+1.58*spray.g;
	} else if (part>.5 && part<1.5) {
		vec2 broad = (world.xz+world.y*vec2(.73,.64))*.146;
		vec4 spray = texture(foliage,abs(fract(broad*.5)*2.-1.));
		float sap = texture(cloud,broad*.78,1.28).g;
		if (spray.a<.32 && sap<.46) {
			discard;
		}
		surface *= .57+1.11*spray.g+.53*sap;
	} else if (part>2.5) {
		vec2 cliff = vec2(world.x+.36*world.z+.11*world.y,world.y-.18*world.x);
		vec2 veins = texture(cloud,cliff*vec2(.132,.025)).rg;
		vec2 chips = texture(cloud,cliff*vec2(.43,.34)).rg;
		float shelf = texture(cloud,cliff*vec2(.042,.29)+.12*veins).g;
		float moss = smoothstep(.38,.67,veins.g+.29*chips.r);
		float wet = smoothstep(.42,.63,veins.r)*smoothstep(.36,.55,shelf);
		surface *= .28+.61*chips.g+1.04*smoothstep(.21,.52,shelf);
		surface += vec3(.049,.105,.018)*moss*chips.g;
		surface += vec3(.16,.198,.19)*wet;
	} else {
		vec2 uv = (world.xz+world.y*vec2(.58,.32))*.089;
		float veins = texture(cloud,uv,.87).g;
		surface *= .41+1.59*veins;
	}
	ALBEDO = mix(surface,haze.rgb,haze.a);
}
