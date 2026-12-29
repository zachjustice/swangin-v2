shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled, depth_draw_never;
#include "res://shaders/violet_light.gdshaderinc"

uniform sampler2D cloud : filter_linear_mipmap, repeat_enable;
varying vec4 haze;

void vertex() {
	vec3 world = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	haze = reach_haze(world,world-CAMERA_POSITION_WORLD);
}

float channel(float x, float half_width) {
	return 1.-smoothstep(.35,1.05,abs(x)/half_width);
}

void fragment() {
	float t = clamp(UV.y,.0,1.);
	float x = UV.x;
	float elapsed = 4.69*sqrt(t+.003)-TIME;
	float spread = smoothstep(.0,.53,t);
	float lip = 1.-smoothstep(.0,.043,t);
	vec2 slip = vec2(x*.64,elapsed*.069);
	float curl = textureLod(cloud,slip,4.25).g-.384;
	float filament = textureLod(cloud,slip*vec2(2.7,1.46)+vec2(.11,.32),3.28).g-.384;
	float lace = textureLod(cloud,slip*vec2(5.11,4.33)+.047*curl,2.91).g-.384;
	float foam = textureLod(cloud,vec2(x*.84,t*.94-TIME*.031)+.16*curl,3.7).g-.384;
	float drift = (.057+.14*spread)*curl+.027*filament+.014*sin(14.*t);
	float p = x+drift;
	float left = channel(p-.442+.013*t,.052+.042*spread);
	float right = channel(p-.553-.024*spread,.035+.043*spread);
	float middle = channel(p-.502+.039*spread,.013+.008*spread);
	float rain = channel(p-.34+.041*spread,.018+.032*spread);
	float trail = channel(p-.635-.077*spread,.012+.033*spread);
	float crest = channel(x-.49,.15)*lip;
	float water = left+.81*right+.41*middle+.38*rain+.34*trail;
	float gap = smoothstep(-.148,.111,filament+.43*curl+.61*lace);
	float sheet = water*(.40+.63*gap)+.51*crest;
	sheet *= 1.-smoothstep(.2,.69,t-.26*curl);
	float spray = channel(x-.5-.14*foam,.14+.33*spread);
	float plume = smoothstep(.091,.5,t)*(1.-smoothstep(.44,.97,t));
	float mist = spray*plume*(.09+.39*smoothstep(-.132,.123,foam+.38*curl));
	vec3 white = mix(vec3(.331,.57,.693),vec3(1.26,1.46,1.62),gap);
	vec3 aerated = mix(vec3(.47,.716,.811),white,smoothstep(.0,.57,sheet));
	ALBEDO = mix(aerated,haze.rgb,.77*haze.a);
	ALPHA = min(.92,mist+sheet*(1.-mist))*(1.-smoothstep(218.,321.,length(VERTEX)));
}
