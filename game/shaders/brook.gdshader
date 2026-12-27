shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx, cull_disabled;
#include "res://shaders/surface.gdshaderinc"
uniform sampler2D ripple : source_color, filter_linear_mipmap, repeat_enable;
uniform vec3 light;
varying vec3 p;

void vertex() {
	p = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
}

void fragment() {
	vec2 uv = p.xz*.06;
	float flow = TIME*.086;
	vec3 eddy = texture(ripple,uv+vec2(.0,-flow)).rgb;
	vec3 strip = texture(ripple,uv*vec2(1.17,.41)-vec2(.117,flow*.53)+eddy.gb*.17).rgb;
	vec2 d = (strip.gb-eddy.gr)*.59;
	vec3 normal = normalize(vec3(d.x,1.,d.y));
	float ring = pow(max(.0,1.-abs(dot(normal,normalize(CAMERA_POSITION_WORLD-p)))),3.);
	float bubbles = smoothstep(.36,.68,eddy.g+strip.g*.73);
	float spray = 1.-smoothstep(.9,9.,length(p.xz-vec2(-6.,-67.)+eddy.gb*11.));
	vec3 stream = mix(vec3(.018,.107,.139),vec3(.22,.33,.38),ring);
	ALBEDO = stream + vec3(.58,.62,.61)*(spray*.31+bubbles*(.57+spray));
	float shade = 1.-light.y*.87;
	EMISSION = stream*shade*.26+vec3(.048,.078,.093)*ring;
	NORMAL = (VIEW_MATRIX*vec4(normal,.0)).xyz;
	surface_detail(WATER_MAP,uv-vec2(.0,flow),VERTEX,.87,.18*bubbles,NORMAL,ROUGHNESS);
	SPECULAR = .35;
}
