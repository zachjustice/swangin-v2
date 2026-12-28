shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
#include "res://shaders/surface.gdshaderinc"
#include "res://shaders/forest_dapple.gdshaderinc"
#include "res://shaders/forest_wind.gdshaderinc"

uniform sampler2D grain : filter_linear_mipmap, repeat_enable;
uniform sampler2D cushion : filter_linear_mipmap, repeat_enable;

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
	float groove = textureLod(grain,along,max(lod,4.53)).g;
	float patch = textureLod(cushion,UV*vec2(.5,.37),max(lod-.6,4.5)).g;
	float ridge = TAU*along.x + 1.3*sin(4.*along.y);
	float curl = cos(ridge);
	float streak = .62*curl + .19*sin(2.*ridge+4.1*along.y) + 3.3*(groove-.29);
	float sun = smoothstep(-.28,.63,dot(n,incident));
	float highlights = smoothstep(.41,.77,streak+.24*n.y);
	float cuts = 1.-smoothstep(-.79,-.53,streak);
	vec3 wood = mix(vec3(.239,.104,.071),vec3(.387,.188,.091),highlights);
	wood = mix(wood,vec3(.679,.323,.136),sun*smoothstep(.86,1.05,streak+.23*n.y));
	wood *= (.94+.2*groove) * (1.-.24*cuts);
	wood = mix(wood,vec3(.30,.139,.088),.9*COLOR.b);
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
	surface_detail(moss>.5 ? MOSS_MAP : BARK_MAP,along,VERTEX,.14,.04,NORMAL,ROUGHNESS);
}
