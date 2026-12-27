shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx, cull_disabled;
#include "res://shaders/surface.gdshaderinc"

uniform float wind = 1.;
varying flat vec3 dye;
varying float shelter;
varying flat float broadleaf;
varying flat float lean;
varying float slope;

void vertex() {
	vec3 root = MODEL_MATRIX[3].xyz;
	vec3 view = CAMERA_POSITION_WORLD-root;
	vec3 n = normalize(view+vec3(.01,.0,.0));
	vec3 up = vec3(.0,1.,.0);
	vec3 side = normalize(cross(up,n)+vec3(.00001,.0,.0));
	vec3 face = cross(side,up);
	vec3 vertical = normalize(mix(up,cross(n,side),smoothstep(.24,.98,n.y)*.87));
	float width = length(MODEL_MATRIX[0].xyz);
	float height = length(MODEL_MATRIX[1].xyz);
	float phase = TIME*.87+.25*root.x+.43*root.z;
	VERTEX.x += wind*VERTEX.y*VERTEX.y*.0124*(sin(phase)+.68*sin(2.3*phase));
	shelter = mix(.12,.91,VERTEX.y);
	dye = INSTANCE_CUSTOM.yzw;
	broadleaf = step(.5,INSTANCE_CUSTOM.x);
	lean = 2.*fract(2.*INSTANCE_CUSTOM.x)-1.;
	vec3 crown = root+up*height*.46;
	vec3 point = side*(VERTEX.x*width)+vertical*((VERTEX.y-.46)*height)+face*(VERTEX.z*width);
	VERTEX = point;
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(vec4(1.,0.,0.,0.),vec4(0.,1.,0.,0.),vec4(0.,0.,1.,0.),vec4(crown,1.));
	NORMAL = normalize(mat3(transpose(MODEL_MATRIX))*normalize(point+up*height*.51));
	slope = clamp(-root.y*.016,.0,1.);
}

void fragment() {
	// Split the distant firs into overlapping tiers, with the two sides
	// hanging at different heights. Leave the highest shoot unbroken.
	float x = UV.x-.5+lean*.092*(.83-UV.y);
	vec2 p = vec2(abs(x),UV.y);
	float tier = fract(p.y*(4.7+lean*.52)+.19*sign(x)+.43*lean);
	float fir = p.x-p.y*(.40+.045*lean) - min(.13,p.y*.5)*tier;
	// Give hardwoods one higher windward crown and two broad side boughs.
	float side = lean*sign(x);
	float top = length(vec2(1.12*p.x,p.y-.306))-.302;
	float shoulder = length(p-vec2(.187+.025*side,.421+.094*side))-.251;
	float skirt = length(p-vec2(.116,.581-.035*side))-.207;
	float oak = min(top,min(shoulder,skirt));
	float shape = mix(fir,oak,broadleaf);
	float bottom = mix(.85-.23*p.x,.81,broadleaf);
	bool trunk = p.x<.037 && p.y>.51;
	surface_detail(trunk ? BARK_MAP : MOSS_MAP,UV,VERTEX,.38,-.07,NORMAL,ROUGHNESS);
	if ((shape>.0 || p.y>bottom) && !trunk) {
		discard;
	}
	// Two large patches of colour read as dapple from across the gorge.
	float plane = mix(x+.19*tier+.07*lean,.64*x+.9*(shoulder-top),broadleaf);
	float light = smoothstep(.04,.14,plane+.36*(.53-p.y));
	vec3 color = mix(vec3(.039,.179,.165),vec3(.098,.273,.175),broadleaf);
	color += mix(vec3(.043,.063,.032),vec3(.119,.104,.031),broadleaf)*light;
	if (trunk && p.y>bottom) {
		color = vec3(.147,.097,.068);
	}
	ALBEDO = color * dye * (.61 + .49*shelter) * (1.-slope*.31);
}
