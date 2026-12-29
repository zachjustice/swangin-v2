shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx, fog_disabled;

#include "res://shaders/violet_light.gdshaderinc"
#include "res://shaders/clear_view.gdshaderinc"

uniform sampler2D rind : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D furrows : filter_linear_mipmap, repeat_enable;
uniform sampler2D finish : filter_linear_mipmap, repeat_enable;
uniform sampler2D grain : filter_linear_mipmap, repeat_enable;
uniform sampler2D moss : filter_linear_mipmap, repeat_enable;
varying vec3 world;
varying vec4 haze;
varying vec3 breakage;
varying float trunk;
varying float sunlight;

void vertex() {
	world = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	haze = reach_haze(world,world-CAMERA_POSITION_WORLD);
	sunlight = reach_dapple(world);
	trunk = smoothstep(45.,69.,length(world.xz));
	float distance_scale = smoothstep(16.,53.,length(world*vec3(1.,.65,1.)));
	vec2 g = (world.xz+world.y*vec2(.374,.136))*vec2(.193,.217);
	vec2 warp = sin(g+vec2(.3,-.6)*sin(g.yx));
	breakage = vec3(warp*distance_scale,distance_scale);
}

vec3 relief(vec3 n, vec3 p, vec2 uv, vec2 xy) {
	vec3 dx = dFdx(p);
	vec3 dy = dFdy(p);
	vec2 u = dFdx(uv);
	vec2 v = dFdy(uv);
	vec3 s = dx*v.y-dy*u.y;
	vec3 t = dy*u.x-dx*v.x;
	vec2 weights = xy*sign(u.x*v.y-u.y*v.x)*inversesqrt(max(vec2(dot(s,s),dot(t,t)),vec2(1.e-15)));
	vec3 offset = s*weights.x-t*weights.y;
	return normalize(n+offset-n*dot(n,offset));
}

void fragment() {
	if (COLOR.a>.99 && covers_climber(VERTEX,FRAGCOORD.xy,vec2(1.26,1.79))) {
		discard;
	}
	vec3 normal = mat3(INV_VIEW_MATRIX)*NORMAL;
	float crown = smoothstep(-.05,.97,normal.y);
	float proximity = 1.-smoothstep(8.,44.,-VERTEX.z);
	vec2 w = world.xz+world.y*vec2(.357,.511);
	vec2 uv = UV*vec2(1.,1.28);
	vec2 g = (world.xz+world.y*vec2(.238,.776))*.024;
	vec3 flake = texture(moss,g,1.7).rgb;
	uv += breakage.xy*vec2(.032,.12)+breakage.z*vec2(.027,.063)*(flake.rb-.28);
	uv.y += .074*breakage.z*sin(world.x*.46+world.z*.38+world.y*.09);
	uv += trunk*(vec2(.144,.31)*breakage.xy+vec2(.354,.53)*(flake.br-.37));
	float rings = texture(grain,uv*vec2(1.,.63),2.7).g-.30;
	uv.x += .012*rings+.027*sin(uv.y*3.4+1.31*sin(TAU*uv.x));
	uv.y += .028*sin(uv.x*TAU+.64*uv.y);
	vec2 small = vec2(uv.x*3.+.43,uv.y*2.12-.27);
	float grain_detail = texture(grain,small,-.36).g;
	vec3 wood = texture(rind,uv,-.59).rgb;
	if (trunk>.0) {
		float value = textureLod(rind,uv,7.65).g;
		wood *= mix(1.,.104/(.011+value),trunk);
	}
	vec2 ao_rough = vec2(.87,.793);
	if (proximity>.0) {
		ao_rough = mix(ao_rough,texture(finish,uv).rg,proximity);
	}
	vec2 ridges = texture(furrows,uv,-.28).rg*2.-1.;
	float pool = texture(moss,w*.125,2.).g;
	vec3 sprouts = texture(moss,UV*vec2(3.,5.1)).rgb;
	float colony = .48*crown+.34*COLOR.g+.75*(pool-.38)+.44*(sprouts.g-.38)+.19*rings;
	float collar = smoothstep(.49,.86,COLOR.g)*smoothstep(.14,.48,pool)*.16;
	float weather = smoothstep(.33,.56,pool)*smoothstep(.27,.52,sprouts.g);
	weather = max(weather,breakage.z*smoothstep(.46,.65,flake.g)*smoothstep(.29,.61,sprouts.g));
	float coat = max(.83*weather,smoothstep(.674,.836,colony+collar));
	float wet = smoothstep(.48,.79,crown*.24+ao_rough.r*.54+.24-pool*.52+grain_detail*.31);
	float plate = smoothstep(.21,.54,.71*grain_detail+.34*sprouts.r+.36*pool);
	float water = wet*(1.-coat)*(.39+.61*plate);
	float pores = clamp(.32+2.24*grain_detail,.37,2.05);
	float hollow = smoothstep(.12,.79,ao_rough.r);
	float fissure = smoothstep(.037,.252,wood.g);
	vec3 fiber = wood*vec3(.986,.79,.693)*mix(.64,1.07,hollow)*pores*(.594+1.13*fissure);
	fiber *= (.989+.89*rings)*(1.-.21*wet)*mix(1.,.62+.83*flake.g,breakage.z);
	vec3 turf = sprouts*sprouts*vec3(.45,.286,.133)+vec3(.009,.017,.004);
	float scale = smoothstep(.412,.509,.36*sprouts.g+.325*flake.g+.35*pool+.28*rings);
	vec3 lichen = (vec3(.061,.068,.053)+sprouts.g*vec3(.262,.298,.219))*pores;
	float spots = scale*smoothstep(.305,.501,.97*grain_detail-.24*rings+.458*pool-.07*wet)*(.99-.43*coat);
	vec3 surface = mix(mix(fiber,turf,coat),lichen,spots);
	float sun = sunlight;
	if (-VERTEX.z<26.) {
		sun = mix(sunlight,reach_dapple(world),1.-smoothstep(16.,26.,-VERTEX.z));
	}
	float exposure = (.224+.911*COLOR.r)*(.97+.08*crown)*(.72+.46*sun);
	float visibility = 1.-haze.a;
	ALBEDO = surface*exposure*visibility;
	vec2 slope = ridges*mix(.99,1.44,proximity)*(1.-.7*coat-.27*water);
	NORMAL = relief(NORMAL,VERTEX,uv,slope);
	float breaks = clamp(.18*(pores-1.)+.07*rings,-.13,.16);
	ROUGHNESS = clamp(mix(ao_rough.g*.88-.42*water,.89,coat)-breaks+.19*(1.-proximity),.17,.96);
	SPECULAR = (.08+.56*fissure)*(.48+.61*plate)*(.42+.61*sun)*visibility*(1.-.56*coat);
	AO = mix(.42+.58*ao_rough.r,.92,coat)*clamp(.28+.96*COLOR.r,.16,1.);
	float rake = 1.-max(.0,dot(NORMAL,VIEW));
	vec3 half_dir = normalize(VIEW+mat3(VIEW_MATRIX)*REACH_SUN);
	float spot = clamp(dot(half_dir,NORMAL),.0,1.);
	float gloss = (1.-coat)*sun*water*proximity*pow(spot,57.);
	vec3 glaze = vec3(.067,.072,.086)*rake*rake*water*sun+vec3(.13,.116,.079)*gloss;
	vec3 bounce = surface*vec3(.269,.248,.218)*(.51+.49*sun)*COLOR.r;
	EMISSION = mix(bounce+glaze,haze.rgb,haze.a);
}
