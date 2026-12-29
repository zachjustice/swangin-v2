shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;

#include "res://shaders/clear_view.gdshaderinc"
#include "res://shaders/violet_wind.gdshaderinc"
#include "res://shaders/violet_light.gdshaderinc"

uniform sampler2D leaf_skin : filter_linear_mipmap, repeat_disable;
instance uniform vec2 fade_range;
varying flat float kind;
varying vec3 daylight;
varying vec4 haze;

void vertex() {
	kind = floor(UV.x+.0001);
	vec3 p = MODEL_MATRIX[3].xyz;
	float distance_to_eye = distance(CAMERA_POSITION_WORLD,p);
	if (distance_to_eye>=fade_range.y) {
		VERTEX = vec3(.0);
		daylight = vec3(.0);
		haze = vec4(.0);
	} else {
		float detail = 1.-smoothstep(7.,29.,distance_to_eye);
		float fade = smoothstep(fade_range.x,fade_range.y,distance_to_eye);
		if (detail>.0 && kind!=5. && kind!=6.) {
			float bend = min(1.4,dot(VERTEX,VERTEX));
			float wave = sin(dot(p.xz,vec2(1.4,.81))+TIME*2.39+VERTEX.x*4.);
			vec3 wind = transpose(mat3(MODEL_MATRIX))*breeze(p,TIME)/max(.01,length(MODEL_MATRIX[0].xyz));
			VERTEX += smoothstep(.0,.41,detail)*bend*(wind*.039+vec3(.0,.014*wave,.0));
		}
		VERTEX *= 1.-fade;
		vec3 world = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
		haze = reach_haze(world,world-CAMERA_POSITION_WORLD);
		daylight = vec3(reach_dapple(world),detail,UV.y);
		COLOR.a = smoothstep(.002,.052,COLOR.g);
		vec2 st = clamp(vec2((UV.x-kind-.01)/.98,UV.y),vec2(.0),vec2(1.));
		vec2 tile = vec2(.0,.5);
		if (kind==1. || kind==7. || kind==10.) {
			float vitality = fract(dot(p,vec3(.173,.387,.293)));
			float flip = step(.5,vitality);
			st.x = mix(st.x,1.-st.x,flip);
			st.y += (vitality-.5)*.42*st.y*(1.-st.y);
			tile = kind==7. ? vec2(.0) : kind==10. ? vec2(.0,.5) : vec2(.5,.0);
			daylight.z = 1.-2.*flip;
			COLOR.rgb *= mix(vec3(.55,.77,.84),vec3(1.12,.94,.8),vitality);
		} else if (kind==5. || kind==6.) {
			tile = vec2(.5);
			if (kind==5.) {
				st = vec2(.44*st.y+.016*sin(23.*st.x),st.x);
			}
		}
		UV = tile+.015625+.46875*st;
	}
}

void fragment() {
	if (covers_climber(VERTEX,FRAGCOORD.xy,vec2(1.81,2.17))) {
		discard;
	}
	float sun = daylight.x;
	float proximity = daylight.y;
	float detail = smoothstep(.0,.18,proximity);
	vec3 pigment = COLOR.rgb;
	vec4 skin = texture(leaf_skin,UV,-.86);
	float wet = .19;
	float thin = .0;
	vec2 relief = vec2(.0);
	vec3 glow = vec3(.0);
	if (kind==1. || kind==7. || kind==10.) {
		float age = 1.-smoothstep(.12,.31,skin.a);
		float vein = smoothstep(.51,.79,skin.b);
		pigment *= .06+1.79*skin.b;
		pigment += pigment.g*vein*vec3(.37,.16,.062);
		pigment = mix(pigment,pigment.g*vec3(.97,.54,.14),.76*age);
		wet = smoothstep(.34,.83,skin.a);
		thin = (1.-.48*vein)*(kind==7. ? .78 : 1.);
		relief = (2.*skin.rg-1.)*vec2(daylight.z,1.)*(.63+.78*proximity);
	} else if (kind==5. || kind==6.) {
		bool gill = kind==6.;
		pigment *= gill ? .34+.86*skin.b : .39+.59*skin.b;
		wet = gill ? .21 : .74*skin.a;
		relief = gill ? (2.*skin.rg-1.)*.61 : (2.*skin.gr-1.)*.15;
		float edge = smoothstep(.936,1.,daylight.z);
		float spores = gill ? .34+skin.b*.83 : .056;
		glow = vec3(.052,.023,.133)*(.17+.83*(1.-sun))*(spores+1.39*edge);
	} else if (kind==2. || kind==8.) {
		pigment *= .68+.65*skin.b;
		thin = .49;
		wet = .28+.24*skin.a;
	}
	vec3 facing = FRONT_FACING ? NORMAL : -NORMAL;
	vec3 n = facing;
	if (proximity>.0) {
		n = normalize(facing+detail*(TANGENT*relief.x+BINORMAL*relief.y));
	}
	vec3 light_dir = mat3(VIEW_MATRIX)*REACH_SUN;
	float incidence = dot(n,light_dir);
	float sky = smoothstep(-.27,.93,(mat3(INV_VIEW_MATRIX)*n).y);
	float eye = clamp(dot(n,VIEW),.0,1.);
	float rim = 1.-eye;
	float back = min(.0,incidence);
	float shelter = .47+.53*COLOR.a;
	float window = (.27+.73*sun)*shelter;
	vec3 key = vec3(2.31,1.89,1.13)*window;
	vec3 ambient = vec3(.29,.382,.43)*shelter*(.64+.36*sky);
	vec3 diffuse = (ambient+key*max(.0,incidence))*(.33+.83*sun);
	vec3 scatter = vec3(1.53,1.29,.26)*thin*back*back*(.09+.91*sun);
	vec3 bounce = vec3(.136,.151,.08)*(.36+.64*sky);
	vec3 wax = vec3(.069,.098,.105)*rim*rim*rim*wet*(.19+.81*sky);
	vec3 glint = vec3(0.);
	if (proximity>.0) {
		float rough = max(.225,.53-.28*wet+.14*(1.-proximity));
		float alpha2 = rough*rough;
		alpha2 *= alpha2;
		vec3 half_ray = light_dir+VIEW;
		float ndh = max(.0,dot(n,half_ray));
		float nh2 = min(1.,ndh*ndh/max(.0001,dot(half_ray,half_ray)));
		float denom = 1.+nh2*(alpha2-1.);
		float gloss = (.137+.291*wet)*(.29+.71*sun)*(.36+.64*COLOR.a);
		float sparkle = .02*gloss*alpha2/(denom*denom*max(.19,eye));
		glint = detail*key*min(sparkle*(.21+.26*wet),.36)*clamp(4.*incidence,.0,1.);
	}
	vec3 lit = pigment*(diffuse+scatter+bounce)+glow+wax+glint;
	ALBEDO = mix(lit,haze.rgb,haze.a);
}
