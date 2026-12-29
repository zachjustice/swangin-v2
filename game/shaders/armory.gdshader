shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
#include "res://shaders/surface.gdshaderinc"

uniform sampler2D wear : filter_linear_mipmap, repeat_enable;
instance uniform float occlusion = 0.;
instance uniform float charge = 1.;
instance uniform float heat = 0.;
instance uniform float locked = 0.;
varying flat float finish;
varying float cell;

void vertex() {
	finish = floor(COLOR.a * 16.);
	cell = VERTEX.y > .038 ? floor((-VERTEX.z-.295)/.016) / 8. : (-VERTEX.z-.264)/.166;
}

void fragment() {
	vec4 grit = texture(wear,UV);
	vec4 dust = texture(wear,UV*2.1);
	float patina = grit.g+.4*dust.a;
	bool rubber = finish == 0. || finish == 4.;
	bool enamel = finish == 2.;
	bool rim = finish == 8.;
	bool edge = finish == 5.;
	bool bore = finish == 9.;
	float spec = rubber ? .23 : (enamel ? .35 : .76);
	vec3 pigment = COLOR.rgb*(.72+.42*patina);
	float abrasion = smoothstep(.59,1.13,patina);
	float chips = smoothstep(.58,.80,dust.r)*smoothstep(.36,.7,grit.b);
	if (rim || enamel) {
		float wear_amount = rim ? .22+.7*abrasion : chips*.48;
		pigment = mix(pigment,vec3(.60,.53,.39),wear_amount);
	}
	if (finish == 3.) {
		pigment = mix(pigment,vec3(.049,.143,.107),.52*chips);
	}
	float bias = rubber ? .12 : (enamel ? -.04 : -.20);
	float depth = rubber ? .37 : .20;
	surface_detail(rubber ? WEAR_MAP : IRON_MAP,UV,VERTEX,depth,bias,NORMAL,ROUGHNESS);
	SPECULAR = spec;
	METALLIC = rubber || bore ? .02 : (enamel ? .38 : .78);
	float fresnel = 1.-clamp(dot(NORMAL,VIEW),0.,1.);
	EMISSION = pigment*(.14+.12*fresnel);
	if (edge) {
		ROUGHNESS = .21;
		EMISSION += vec3(.42,.57,.61)*(.68+.65*fresnel);
	} else if (finish == 6.) {
		EMISSION += COLOR.rgb*(1.4+1.8*heat);
	} else if (finish == 7.) {
		float filled = 1.-smoothstep(charge-.01,charge+.01,cell);
		vec3 tint = mix(COLOR.rgb,vec3(1.,.12,.013),locked);
		float pulse = sin(TIME*18.-24.*cell);
		pigment = tint*(.055+.64*filled);
		EMISSION = tint*(.08+filled*(.76+heat*(1.2+.31*pulse)));
	}
	ALBEDO = clamp(pigment,vec3(.0),vec3(1.));
	if (occlusion > 0.001) {
		float noise = fract(52.982 * fract(dot(FRAGCOORD.xy, vec2(0.06711, 0.00584))));
		if (noise < occlusion) {
			discard;
		}
	}
}
