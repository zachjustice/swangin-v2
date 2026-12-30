shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
#include "res://shaders/surface.gdshaderinc"

const float FUR_U = 10.;
const float INK_U = 11.;

uniform vec3 neck;
uniform vec3 arms;
uniform vec3 paws;
uniform sampler2D woodcut : filter_linear_mipmap, repeat_disable;
uniform sampler2D wear : filter_linear_mipmap, repeat_enable;
instance uniform float occlusion : hint_range(0.0, 1.0) = 0.0;
instance uniform float protection : hint_range(0.0, 1.0) = 0.0;
instance uniform float moon = 0.0;
instance uniform bool sunreach = false;
instance uniform vec3 sun = vec3(.4176,.6157,-.6683);
instance uniform float marked = 0.0;
instance uniform float surge = 0.0;
instance uniform vec4 scar_a = vec4(0.);
instance uniform vec4 scar_b = vec4(0.);
instance uniform vec4 scar_c = vec4(0.);
varying vec3 cloth_point;
varying float height;
varying flat float finish;

vec3 cut_fur(vec3 rgb, vec2 p) {
	vec3 marks = texture(woodcut,(p+vec2(.36,.06))/vec2(.72,.54)).rgb-.5;
	float scale = max(length(dFdx(p)),length(dFdy(p)));
	float visible = 1.-smoothstep(.0014,.004,scale);
	float strength = .94+marks.r/3.8;
	float broken = marks.g/.75+marks.b*visible/1.3;
	return max(vec3(.002),rgb*strength+(rgb+.036)*vec3(1.,.90,.72)*broken);
}

float stain(vec4 mark) {
	vec3 gap = cloth_point-mark.xyz;
	return dot(gap,gap)/max(.00001,mark.w*mark.w);
}

void vertex() {
	cloth_point = VERTEX;
	height = VERTEX.y;
	finish = floor(COLOR.a * 16.0);
}

void fragment() {
	vec3 pigment = clamp(COLOR.rgb,vec3(.003),vec3(1.));
	bool coat = abs(UV.x-FUR_U)<.5;
	bool paint = abs(UV.x-INK_U)<.5;
	bool hide = finish == 5. || finish == 12.;
	bool fur = finish == 2. || finish == 4. || finish == 14.;
	float edge = clamp(1. - dot(VIEW, NORMAL), .0, 1.);
	float relief = .29;
	float bias = .04;
	float layer = CLOTH_MAP;
	if (paint) {
		pigment *= 1.05;
	} else if (coat) {
		pigment = cut_fur(pigment,vec2(UV.x-FUR_U,1.-UV.y));
	} else if (fur || finish == 3.) {
		if (finish == 2.) {
			pigment *= neck;
		} else if (finish == 4.) {
			pigment *= arms;
		} else if (finish == 14.) {
			pigment *= paws;
		}
		pigment *= 1.14;
		layer = WEAR_MAP;
		relief = fur ? .18 : .31;
		bias = fur ? .30 : .21;
		if (fur) {
			vec4 grain = texture(wear,UV*vec2(3.8,6.2));
			float fleece = grain.a-.5;
			if (finish == 14.) {
				vec2 brush = UV*vec2(8.6,16.5);
				brush.x += .019*sin(UV.y*84.+UV.x*63.);
				fleece += texture(wear,brush).a-.5;
				pigment += vec3(.008,.008,.010)*edge;
			}
			pigment *= 1.+.62*fleece+.27*(grain.b-.5);
			SPECULAR = .18;
		} else {
			SPECULAR = .25;
		}
	} else if (finish == 6.) {
		pigment = vec3(.83,.478,.164)*clamp(.58+1.72*pigment.r,.44,1.16);
		layer = IRON_MAP;
		METALLIC = .81;
		relief = .26;
		bias = -.024;
	} else if (finish == 7.) {
		pigment = mix(vec3(.021,.014,.014),vec3(.81,.73,.61),smoothstep(.29,.40,pigment.r));
	} else if (hide) {
		float patina = texture(wear,UV*1.43).g-.5;
		pigment = pigment*(1.26+1.13*patina)+vec3(.009,.005,.003);
		pigment += vec3(.047,.027,.012)*smoothstep(.12,.43,patina);
		layer = WEAR_MAP;
		relief = .35;
		bias = .10-.23*patina;
		SPECULAR = .32;
	} else {
		float dye = texture(wear,UV*1.28).r-.5;
		pigment = pigment*(1.48+.87*dye) + vec3(.012,.011,.007);
		if (finish == 15. && abs(UV.y-1.)<.0001) {
			float thread = UV.x*129.;
			float fade = 1.-smoothstep(.15,.6,fwidth(thread));
			pigment *= .83+fade*(.32-.85*smoothstep(.27,.43,abs(fract(thread)-.5)));
		}
		SPECULAR = .21;
	}
	if (finish == 7. || finish == 8.) {
		layer = IRON_MAP;
		relief = .036;
		bias = -.21;
	}
	if (scar_a.w > .0 && !coat && !paint && !fur && finish != 7. && finish != 8.) {
		float dist = min(stain(scar_a),min(stain(scar_b),stain(scar_c)));
		float wick = texture(wear,UV*5.).a;
		float spot = 1.-smoothstep(.05+.42*wick,.44+1.23*wick,dist);
		pigment = mix(pigment,vec3(.16,.014,.007)*(.46+wick),spot*.9);
	}
	ALBEDO = clamp(pigment,vec3(.0),vec3(1.));
	float sunward = max(.0,dot(NORMAL,mat3(VIEW_MATRIX)*sun));
	float rim = smoothstep(.76,.91,edge) * sunward;
	if (finish == 3.) {
		rim *= .25;
	}
	EMISSION = pigment*(.22+.19*moon);
	EMISSION += mix(vec3(.21,.087,.015),vec3(.19,.34,.52),moon)*rim;
	if (sunreach) {
		float light = smoothstep(.33,.73,edge)*smoothstep(.16,.88,sunward);
		float edge_light = smoothstep(.57,.86,edge);
		EMISSION += vec3(.88,.415,.081)*light+vec3(.041,.032,.061)*edge_light;
		EMISSION += pigment*vec3(.27,.154,.092);
	}
	EMISSION += vec3(.77,.32,.061)*marked*(.023+.65*edge*edge*edge);
	EMISSION += pigment*marked*vec3(.39,.186,.045);
	if (protection > 0.001) {
		float band = abs(fract(clamp(height,-4.0,4.0) * 0.34 - TIME * 1.32) - 0.5);
		float sweep = 1.0 - smoothstep(0.016, 0.085, band);
		float frost = smoothstep(0.27, 0.94, edge);
		EMISSION += vec3(0.25, 0.66, 0.95) * protection *
			(0.48 * frost + sweep * (0.079 + 0.27 * frost));
	}
	if (finish == 8.0) {
		EMISSION += vec3(.61,.63,.60);
	}
	if (surge > .0) {
		float brush = smoothstep(.41,.72,edge);
		float gold = smoothstep(.70,.91,edge);
		ALBEDO *= 1.-.82*surge;
		EMISSION *= 1.-.72*surge;
		EMISSION += surge*(vec3(.009,.025,.021)+brush*vec3(.45,.14,.026)+gold*vec3(.96,.86,.46));
	}
	surface_detail(layer,UV*3.2,VERTEX,relief,bias,NORMAL,ROUGHNESS);
	if (coat || paint) {
		ROUGHNESS = coat ? .92 : .76;
		SPECULAR = coat ? .13 : .11;
	}
	if (occlusion > 0.001) {
		float noise = fract(52.982 * fract(dot(FRAGCOORD.xy, vec2(0.06711, 0.00584))));
		if (noise < occlusion) {
			discard;
		}
	}
}
