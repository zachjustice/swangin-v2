shader_type spatial;
render_mode unshaded, fog_disabled, shadows_disabled, cull_disabled, depth_prepass_alpha;

uniform vec3 sun;
uniform sampler2D breakers : filter_linear_mipmap, repeat_enable;
uniform sampler2D sprays : filter_linear_mipmap, repeat_disable;
uniform float breeze;

#include "res://shaders/sunreach_air.gdshaderinc"

varying vec3 point;
varying vec3 normal;
varying vec2 side;
varying vec2 spray;

void vertex() {
	point = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	normal = MODEL_NORMAL_MATRIX*NORMAL;
	if (COLOR.r>.1) {
		float width = (UV.x-.5)*180.*COLOR.g;
		point.x -= width;
		vec3 right = normalize(cross(vec3(0.,1.,0.),CAMERA_POSITION_WORLD-point));
		point += right*width;
		VERTEX = point;
		side = vec2(dot(right,sun),dot(normalize(CAMERA_POSITION_WORLD-point),sun));
		spray = (UV+vec2(floor(COLOR.r*15.)-4.*floor(COLOR.r*3.75),.0))*.25;
	}
}

void fragment() {
	vec3 view = point-CAMERA_POSITION_WORLD;
	float distance_to_tree = length(view);
	vec3 ray = normalize(view);
	float glow = max(.0,dot(ray,sun));
	vec3 blue = air(ray,glow);
	vec3 n = normalize(normal);
	vec2 uv = vec2(point.x+.57*point.z,point.y-.36*point.z)/155.;
	float speckle = texture(breakers,uv).a;
	float bark = max(.0,dot(n,sun));
	float leaf = step(.1,COLOR.r);
	float crown = .0;
	if (leaf>.0) {
		vec4 blade = texture(sprays,spray);
		if (blade.a<.39) {
			discard;
		}
		float direction = clamp(.63+side.x*(UV.x-.5)*.76+side.y*.14,.0,1.);
		crown = blade.r*.58+(1.-UV.y)*.35+COLOR.r*.14+direction*.22+.22*(speckle-.5);
	}
	float t = mix(smoothstep(.38,.46,bark)*.35,smoothstep(.52,.83,crown),leaf);
	vec3 cool = mix(vec3(.017,.035,.176),vec3(.025,.093,.37),leaf);
	vec3 exposure = mix(vec3(.044,.145,.42),vec3(.087,.27,.80),leaf);
	vec3 hue = mix(cool,exposure,t);
	float lip = smoothstep(.88,1.,mix(bark*.965,crown,leaf));
	hue += vec3(1.02,.82,.57)*lip*(.38+.95*glow);
	float mist = .31+.62*smoothstep(212.,831.,distance_to_tree);
	float low = 1.-smoothstep(-32.,59.,point.y+15.*(speckle-.5));
	vec3 valley = mix(vec3(.12,.27,.81),blue,.59+.38*pow(glow,4.));
	vec3 fog = mix(valley,blue,smoothstep(255.,719.,distance_to_tree)*.85);
	float strength = mix(mist,1.,low*.99);
	vec3 color = mix(hue,fog,strength);
	ALBEDO = color;
	ALPHA = smoothstep(-42.,14.,point.y+17.*(speckle-.5));
}
