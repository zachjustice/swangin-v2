shader_type spatial;
render_mode specular_disabled;
#include "res://shaders/sunlit.gdshaderinc"
#include "res://shaders/forest_dapple.gdshaderinc"
#include "res://shaders/forest_wind.gdshaderinc"

uniform sampler2D grain : filter_linear_mipmap, repeat_enable;
uniform sampler2D cushion : filter_linear_mipmap, repeat_enable;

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
	// Use broad values from the grain, following the twist of this limb.
	// Suppress fine texture on the nearest surfaces and distant silhouettes.
	vec2 along = UV * vec2(1.,.52);
	vec2 footprint = fwidth(along) * 1024.;
	float lod = log2(max(1.,max(footprint.x,footprint.y)));
	float groove = textureLod(grain,along,max(4.53,lod)).g;
	float patch = textureLod(cushion,UV*vec2(.5,.37),max(4.33,lod-.6)).g;
	// Group the lengthwise grain into long, interrupted strokes across a
	// raised ridge and a cool crease beside it. The angle follows the wood.
	float ridge = TAU*along.x + 1.3*sin(4.*along.y);
	float curl = cos(ridge);
	float streak = .62*curl + .19*sin(2.*ridge+4.1*along.y) + 3.4*(groove-.29);
	float sun = smoothstep(-.28,.63,dot(n,incident));
	float highlights = smoothstep(.41,.77,streak+.24*n.y);
	float cuts = 1.-smoothstep(-.79,-.53,streak);
	vec3 wood = mix(vec3(.239,.104,.071),vec3(.387,.188,.091),highlights);
	wood = mix(wood,vec3(.679,.323,.136),sun*smoothstep(.86,1.05,streak+.23*n.y));
	wood *= 1.-.24*cuts;
	// Tint thicker cushions and break the edges of the moss against bark.
	float coat = .72*n.y + .37*COLOR.g + (patch-.38)*1.1 + .077*curl;
	float moss = smoothstep(.61,.67,coat);
	float blade = smoothstep(.37,.43,patch+.056*curl+.15*(coat-.82));
	vec3 turf = mix(vec3(.127,.253,.062),vec3(.331,.46,.088),blade);
	float light = dapple(n);
	float dry = patch+.016*curl+.22*(coat-.86)+.055*light;
	// The small edges of sun patches merge as a branch recedes.
	float blur = .024+.063*smoothstep(3.8,6.8,lod);
	turf = mix(turf,vec3(.498,.553,.119),sun*smoothstep(.424-blur,.424+blur,dry));
	ALBEDO = mix(wood,turf,moss) * (.38+.77*COLOR.r);
	EMISSION = ALBEDO * solar_color * (.11+.06*moss) * light;
}
