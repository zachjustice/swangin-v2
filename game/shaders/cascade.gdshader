shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx, cull_disabled, blend_mix, depth_draw_never;
#include "res://shaders/surface.gdshaderinc"

uniform sampler2D turbulence : source_color, filter_linear_mipmap, repeat_enable;
uniform float stream = 1.;

void vertex() {
	VERTEX.x += UV.y*(.29-.11*COLOR.b)*sin(COLOR.g*11. + UV.y*16. - TIME*3.*stream);
}

void fragment() {
	float flow = TIME*stream*(1.+.22*COLOR.b);
	float y = clamp(UV.y,.0,1.);
	float lip = 1.-abs(2.*UV.x-1.);
	vec2 a = vec2(UV.x*.43+COLOR.g*3.44, y*1.57-flow*.527);
	vec3 torrent = texture(turbulence,a).rgb;
	vec3 wave = texture(turbulence,a*vec2(.68,1.54)+vec2(.07,.45-flow*.081)).rgb;
	float droplets = (torrent.g-wave.g)*.57;
	float edge = smoothstep(.0,.48,lip+droplets);
	float froth = smoothstep(.038,.28,wave.g*.96+torrent.r*.61);
	float lace = .1*COLOR.b + .12*smoothstep(.45,.83,torrent.g+wave.r);
	float foam = .39*froth+.3*COLOR.r+.237*(1.-y)+lace;
	foam *= .74+.26*smoothstep(.0,.12,y);
	vec3 blue = mix(vec3(.029,.156,.217),vec3(.86,.945,1.),foam);
	ALBEDO = blue;
	surface_detail(WATER_MAP,a,VERTEX,.75,.28*foam,NORMAL,ROUGHNESS);
	SPECULAR = .35;
	EMISSION = blue*.109;
	float separate = .56+.44*froth;
	ALPHA = (.25+.65*foam)*edge*(1.-smoothstep(.61,.99,y))*
		separate*smoothstep(.0,.041,y);
}
