shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
#include "res://shaders/surface.gdshaderinc"
#include "res://shaders/forest_dapple.gdshaderinc"
#include "res://shaders/forest_wind.gdshaderinc"

uniform sampler2D grain : filter_linear_mipmap, repeat_enable;
uniform sampler2D cushion : filter_linear_mipmap, repeat_enable;

const float BARK_BRIGHTNESS = .35;
const float GRAIN_RELIEF = 1.;

float fiber_seed(vec2 id) {
	vec3 h = fract(id.xyx*vec3(.1031,.103,.0973));
	h += dot(h,h.yzx+33.33);
	return fract((h.x+h.y)*h.z);
}

vec3 velvet(vec3 base, vec2 field, vec2 slope, float tuft) {
	vec2 drift = sin(field.yx*.17+sin(field*.23));
	field += 1.12*drift + .33*sin(field.yx*.81);
	slope += .84*drift + vec2(.26,.38);
	float height = .34+.68*tuft;
	for (int i=8; i>0; i--) {
		float pile = float(i)*.125;
		if (pile>height*1.04) { continue; }
		vec2 point = field+slope*pile;
		vec2 cell = floor(point);
		float seed = fiber_seed(cell);
		float fraction = pile/(height*(.66+.38*seed));
		vec2 center = .5+.68*(vec2(seed,fiber_seed(cell+73.))-.5);
		if (fraction<=1. && distance(fract(point),center)<.72-.49*fraction) {
			return mix(base,vec3(.462,.606,.115),pile*.86)*(.82+.32*seed);
		}
	}
	return base*.76;
}

void vertex() {
	vec3 world = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	if (COLOR.a>.0) {
		vec3 offset = twig_bend(world,TIME)*COLOR.a;
		VERTEX += offset;
		world += offset;
	}
	sunlight_plane = project_canopy(world);
}

void fragment() {
	vec3 n = mat3(INV_VIEW_MATRIX) * NORMAL;
	vec2 along = UV * vec2(1.,.52);
	vec2 footprint = fwidth(along) * 1024.;
	float lod = log2(max(1.,max(footprint.x,footprint.y)));
	float patch = textureLod(cushion,UV*vec2(.5,.37),max(lod-.6,4.5)).g;

	float sun = smoothstep(-.28,.63,dot(n,incident));
	vec2 p = vec2(UV.x-.76*UV.y,UV.y);
	float bend = textureLod(grain,p*vec2(.5,.28),max(lod,5.0)).g-.29;
	p.x += .18*bend + .044*sin(3.5*p.y + 2.1*sin(PI*p.x));
	float curl = clamp(bend*5.,-1.,1.);

	vec2 brush = p*vec2(2.,.73);
	float broad = texture(grain,brush,1.6).g;
	float stria = texture(grain,brush*vec2(2.,1.3)+.153,.2).g;
	float thread = texture(grain,brush*vec2(4.,1.85)-.22,.25).g;
	float value = .68*broad+.24*stria+.08*thread;
	float deep = 1.-smoothstep(.175,.256,value);
	float amber = smoothstep(.294,.372,value+.26*bend);
	float glint = smoothstep(.336,.432,stria+.29*(thread-.29));
	vec3 wood = mix(vec3(.084,.034,.029),vec3(.196,.072,.046),smoothstep(.205,.328,value));
	wood += vec3(.253,.101,.036)*amber*(.52+.48*sun);
	wood *= (1.-.45*deep)*(.81+.62*thread);
	wood += vec3(.29,.136,.043)*glint*(.32+.68*sun);
	wood *= exp2(BARK_BRIGHTNESS*vec3(1.,1.22,1.29));

	float coat = .76*n.y + .29*COLOR.g + (patch-.38)*.55 + .049*curl;
	float tuft = smoothstep(.21,.58,texture(cushion,UV*vec2(.93,.61),1.4).g);
	float moss = smoothstep(.52,.62,coat+.072*(tuft-.5));
	float light = dapple(n);
	float crown = smoothstep(.48,1.12,coat);
	vec3 turf = mix(vec3(.051,.157,.046),vec3(.227,.385,.071),crown);
	turf *= .8+.39*tuft;
	float facing = clamp(dot(NORMAL,VIEW),0.,1.);
	turf += vec3(.085,.109,.036)*pow(1.-facing,3.);
	vec2 field = UV * vec2(395.,613.);
	vec3 dx = dFdx(VERTEX);
	vec3 dy = dFdy(VERTEX);
	vec3 across = cross(dy,NORMAL);
	vec3 along_view = cross(NORMAL,dx);
	float area = dot(across,dx);
	vec2 slope = dFdx(field)*dot(across,VIEW)+dFdy(field)*dot(along_view,VIEW);
	float proximity = 1.-smoothstep(8.,17.,length(VERTEX));
	if (proximity*moss>0. && abs(area)>1e-12) {
		slope *= .045/(area*max(.32,facing));
		turf = mix(turf,velvet(turf,field,slope,tuft),proximity*moss);
	}
	ALBEDO = mix(wood,turf,moss) * (.47+.68*COLOR.r);
	float shade = 1.-smoothstep(-.52,.48,dot(n,incident));
	vec3 bounce = vec3(.84,.96,1.1) * solar_color * mix(.04,.34,shade);
	EMISSION = ALBEDO * (bounce + solar_color * (.11+.06*moss) * light);
	float height = (.63*value+.29*stria+.08*thread)*.135;
	vec3 change = dFdx(height)*across+dFdy(height)*along_view;
	vec3 tilt = change*sign(area)/max(abs(area),.0000001);
	float fade = (1.-smoothstep(14.,38.,length(VERTEX)))*(1.-moss);
	surface_detail(moss>.5 ? MOSS_MAP : BARK_MAP,along,VERTEX,.14,.04,NORMAL,ROUGHNESS);
	NORMAL = normalize(NORMAL-GRAIN_RELIEF*fade*tilt/(1.+length(tilt)));
	float edge = texture(grain,brush+vec2(.009,0.),1.6).g;
	float relief_light = clamp((broad-edge)*3.7,-.34,.42)-.26*deep;
	ALBEDO *= 1.+relief_light*GRAIN_RELIEF*fade;
	EMISSION *= 1.+relief_light*GRAIN_RELIEF*fade;
}
