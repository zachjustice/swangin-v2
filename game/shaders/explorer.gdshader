shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
#include "res://shaders/surface.gdshaderinc"

const float FUR_U = 10.;
const float INK_U = 11.;

uniform vec3 neck;
uniform vec3 arms;
uniform vec3 paws;
instance uniform float occlusion : hint_range(0.0, 1.0) = 0.0;
instance uniform float protection : hint_range(0.0, 1.0) = 0.0;
instance uniform float moon = 0.0;
instance uniform vec3 sun = vec3(.4176,.6157,-.6683);
instance uniform float marked = 0.0;
instance uniform float surge = 0.0;
varying float height;
varying flat float finish;

float dab(vec2 p) {
	vec3 k = fract(p.xyx*vec3(.1031,.1030,.0973));
	k += dot(k,k.yzx+33.33);
	return fract((k.x+k.y)*k.z);
}

float pigment_grain(vec2 p) {
	vec2 origin = floor(p);
	vec2 t = fract(p);
	t = t*t*(3.-2.*t);
	return mix(mix(dab(origin),dab(origin+vec2(1.,0.)),t.x),
		mix(dab(origin+vec2(0.,1.)),dab(origin+vec2(1.)),t.x),t.y);
}

float strokes(vec2 p,vec2 tangent,float weight) {
	vec2 cell = floor(p);
	float total = 0.;
	for(int j=-1;j<=1;j++) {
		for(int i=-1;i<=1;i++) {
			vec2 id = cell+vec2(float(i),float(j));
			float g = dab(id);
			float k = dab(id+77.);
			vec2 delta = p-id-vec2(g,k);
			float x = dot(delta,tangent);
			float y = dot(delta,vec2(tangent.y,-tangent.x))+.38*x*(k-.5);
			float w = weight*(.42+.91*g)*(1.-.65*x);
			float cut = smoothstep(.0,.47,.78-abs(x)-abs(y)/max(.01,w));
			total += cut*(dab(id-28.)-.47);
		}
	}
	return total;
}

vec3 cut_fur(vec3 rgb, vec2 p) {
	float h = p.y;
	float grain = pigment_grain(p*vec2(52.,57.));
	float shade = pigment_grain(p*vec2(13.,23.));
	float tilt = mix(.31,-.59,smoothstep(.12,.22,h));
	tilt = mix(tilt,1.37,smoothstep(.27,.33,h));
	tilt += .42*(shade-.5)-.23*sin(29.*abs(p.x));
	vec2 axis = vec2((p.x<.0 ? -1. : 1.)*cos(tilt),sin(tilt));
	float scale = max(length(dFdx(p)),length(dFdy(p)));
	float visible = 1.-smoothstep(.0014,.004,scale);
	float tooth = strokes(p*25.,axis,.156);
	float grain2 = strokes(p*44.+7.1,axis,.095);
	float fiber = strokes(p*69.-62.37,axis,.14);
	float broad = smoothstep(.33,.76,shade)-.5;
	float strength = .94+broad*.136+(grain-.5)*.115;
	float broken = tooth*.51+grain2*.49+fiber*.39*visible;
	return max(vec3(.002),rgb*strength+(rgb+.036)*vec3(1.,.90,.72)*broken);
}

void vertex() {
	height = VERTEX.y;
	finish = floor(COLOR.a * 16.0);
}

void fragment() {
	vec3 pigment = clamp(COLOR.rgb,vec3(.003),vec3(1.));
	bool coat = abs(UV.x-FUR_U)<.5;
	bool paint = abs(UV.x-INK_U)<.5;
	float edge = clamp(1. - dot(VIEW, NORMAL), .0, 1.);
	if (paint) {
		pigment *= 1.05;
	} else if (coat) {
		pigment = cut_fur(pigment,vec2(UV.x-FUR_U,1.-UV.y));
	} else if (finish == 2. || finish == 3. || finish == 4. || finish == 14.) {
		if (finish == 2.) {
			pigment *= neck;
		} else if (finish == 4.) {
			pigment *= arms;
		} else if (finish == 14.) {
			pigment *= paws;
		}
		pigment *= 1.14;
	} else if (finish == 6.) {
		pigment = vec3(.94,.536,.128);
	} else if (finish == 7.) {
		pigment = mix(vec3(.021,.014,.014),vec3(.81,.73,.61),smoothstep(.29,.40,pigment.r));
	} else {
		pigment = pigment*1.56 + vec3(.019,.018,.009);
	}
	ALBEDO = clamp(pigment,vec3(.0),vec3(1.));
	float sunward = max(.0,dot(NORMAL,mat3(VIEW_MATRIX)*sun));
	float rim = smoothstep(.76,.91,edge) * sunward;
	EMISSION = pigment*(.22+.19*moon);
	EMISSION += mix(vec3(.21,.087,.015),vec3(.19,.34,.52),moon)*rim;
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
	float layer = CLOTH_MAP;
	float relief = .68;
	float bias = finish == 9. ? -.28 : .0;
	if (finish == 6.) {
		layer = IRON_MAP;
		METALLIC = .87;
		bias = -.09;
	} else if (finish == 7. || finish == 8.) {
		layer = IRON_MAP;
		relief = .036;
		bias = -.21;
	} else if (finish == 5.) {
		layer = WEAR_MAP;
	} else if (finish == 2. || finish == 3. || finish == 4. || finish == 14.) {
		layer = WEAR_MAP;
		relief = .41;
		bias = .21;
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
