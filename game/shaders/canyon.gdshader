shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
#include "res://shaders/surface.gdshaderinc"

uniform sampler2D strata : filter_linear_mipmap, repeat_enable;
uniform sampler2D moss : filter_linear_mipmap, repeat_enable;
instance uniform vec3 extent = vec3(1.);
instance uniform bool carved = false;
instance uniform bool meadow = false;
varying vec3 local;
varying vec3 world;

void vertex() {
	local = VERTEX;
	world = (MODEL_MATRIX * vec4(VERTEX,1.)).xyz;
}

void fragment() {
	vec3 n = mat3(INV_VIEW_MATRIX) * NORMAL;
	float edge = extent.y - local.y;
	float foot = extent.y + local.y;
	vec2 wall = abs(n.x)>abs(n.z) ? world.zy : world.xy;
	vec2 plane = abs(n.y)>.65 ? world.xz : wall;
	float grain = texture(strata,plane*vec2(.19,.072),1.).g;
	float worn = texture(moss,plane*.38,1.).g;
	float broad = texture(moss,plane*.045,2.).g;
	// Long weathered beds run all the way around the column. Break them
	// up with finer washes so there is a clear scale even on a close pass.
	float ledge = world.y+.109*world.x-.046*world.z+.83*sin(.26*world.z)+2.1*(broad-.36);
	float seam = sin(ledge*1.32)+.55*sin(.49*ledge+1.6);
	float layer = smoothstep(.11,.62,broad+.17*seam+.27*(grain-.31));
	vec3 rock = mix(vec3(.287,.151,.103),vec3(.521,.302,.181),layer);
	float sandstone = smoothstep(.43,.59,broad+.26*sin(.6*ledge)+.17*(grain-.27));
	rock = mix(rock,vec3(.635,.431,.283),sandstone*.61);
	rock *= .88+.12*smoothstep(-.82,-.28,seam)+.12*(worn-.31);
	rock = mix(rock,vec3(.145,.18,.099),1.-smoothstep(.0,2.6,world.y-4.6*(broad-.23)));
	if (carved) {
		rock = mix(vec3(.054,.137,.146),vec3(.09,.224,.221),layer);
		// Weathered ochre bands distinguish hanging grips from the cliffs.
		float line = min(abs(edge-.44)-.142,abs(foot-.22)-.064);
		line = min(line,abs(edge-.79)-.044);
		float across = abs(n.x) > .5 ? local.z : local.x;
		float seal = abs(across)+abs(local.y);
		if (abs(n.y)>.5) {
			seal = abs(local.x)+abs(local.z);
		}
		line = min(line,min(abs(seal-1.)-.092,seal-.48));
		float mark = 1.-smoothstep(-.018,.021+fwidth(line),line+worn*.073-.026);
		rock = mix(rock,vec3(.91,.492,.102),mark);
	}
	vec3 turf = mix(vec3(.074,.174,.071),vec3(.321,.406,.109),
			smoothstep(.19,.52,.65*broad+.35*worn));
	if (meadow) {
		float path = abs(world.x+2.2*sin(world.z*.098))+8.*(broad-.35)+1.7*(worn-.31);
		float dry = 1.-smoothstep(3.6,5.2,path);
		float fleck = smoothstep(.4,.47,worn+.39*(grain-.37));
		turf = mix(turf,vec3(.574,.351,.159)*(.72+.4*worn+.27*fleck),dry);
	} else if (carved) {
		// Planks and worn lane markings give a running start a sense of scale.
		float plank = world.z*2.25+.03*grain;
		float joint = abs(fract(plank+.5)-.5);
		float board = smoothstep(.014,.024+fwidth(plank),joint);
		board = mix(board,1.,smoothstep(.08,.34,fwidth(plank)));
		float grainline = texture(strata,world.zx*vec2(.23,.09),1.7).g;
		turf = mix(vec3(.484,.221,.087),vec3(.814,.468,.189),grainline+.16*fract(floor(plank+.5)*.618));
		turf *= .55+.45*board;
		vec2 rim = extent.xz-abs(local.xz);
		float rail = abs(min(rim.x,rim.y)-.36)-.095;
		float arrow = max(abs(local.z-.66*abs(local.x)+extent.z-1.53)-.24,abs(local.x)-1.61);
		float paint = 1.-smoothstep(.0,.045+fwidth(rail),min(rail,arrow)+.06*worn);
		turf = mix(turf,vec3(.93,.813,.48),paint);
	}
	float moss_depth = carved ? .12 : .33+1.92*smoothstep(.23,.57,broad+.5*(grain-.35));
	float cap = max(smoothstep(.58,.89,n.y),1.-smoothstep(.0,.15,edge-moss_depth-.65*(worn-.31)));
	if (!carved && !meadow) {
		turf *= .45+.55*max(smoothstep(.28,.93,n.y),1.-smoothstep(.0,.68,edge));
	}
	vec3 base = mix(rock,turf,cap);
	float shade = meadow ? 1. : .74+.26*smoothstep(.0,4.,world.y);
	ALBEDO = base * (.84+.33*grain+.15*worn) * shade;
	float material = cap>.5 ? (carved ? TIMBER_MAP : MOSS_MAP) : STONE_MAP;
	vec2 grain_uv = carved && n.y>.65 ? world.zx*vec2(.23,.09) : plane*vec2(.28,.21);
	surface_detail(material,grain_uv,VERTEX,.84,.0,NORMAL,ROUGHNESS);
}
