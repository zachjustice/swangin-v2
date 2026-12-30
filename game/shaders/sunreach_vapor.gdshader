shader_type spatial;
render_mode unshaded, fog_disabled, depth_draw_never, cull_disabled, shadows_disabled;

uniform sampler2D atlas : filter_linear_mipmap, repeat_disable;
uniform sampler2D depth : hint_depth_texture, filter_nearest, repeat_disable;
uniform vec3 sun;
uniform float breeze;
instance uniform vec2 cell;
instance uniform float thickness;

#include "res://shaders/sunreach_air.gdshaderinc"

varying flat vec4 aspect;
varying vec3 ray;
varying vec2 tile;

void vertex() {
	vec3 center = MODEL_MATRIX[3].xyz;
	center.xz += sin(breeze*.034+cell.yx*1.72)*vec2(8.,4.7);
	vec3 eye = CAMERA_POSITION_WORLD-center;
	float gap = length(eye);
	vec3 back = normalize(eye+vec3(.0001,0.,0.));
	vec3 right = normalize(cross(vec3(0.,1.,0.),back));
	vec3 up = normalize(cross(back,right));
	float side = dot(sun,right);
	float frontal = dot(sun,back);
	float span = length(MODEL_MATRIX[0].xyz);
	vec3 world = center+span*(VERTEX.x*right+VERTEX.y*(up*thickness));
	vec2 uv = vec2(dot(sun,cross(MODEL_MATRIX[3].xyz,vec3(.0,1.,.0)))<.0 ? 1.-UV.x : UV.x,UV.y);
	tile = (cell+uv)*vec2(.5,.25);
	aspect = vec4(side,frontal,gap,back.y);
	ray = world-CAMERA_POSITION_WORLD;
	POSITION = PROJECTION_MATRIX*VIEW_MATRIX*vec4(world,1.);
}

void fragment() {
	vec4 cloudy = texture(atlas,tile,-.74);
	vec3 dir = normalize(ray);
	float elevation = aspect.w;
	float lens = aspect.z;
	float glow = max(.0,dot(dir,sun));
	float front = max(.0,aspect.y);
	float rim = max(.0,-aspect.y);
	float flank = abs(aspect.x);
	float age = smoothstep(142.,764.,lens);
	float y = 1.-UV.y;
	float illumination = .33*front*cloudy.r+(.26+.59*flank)*cloudy.g+(.27+.33*rim)*cloudy.b;
	illumination += .25*smoothstep(.36,.82,y)+.12*elevation;
	float light = smoothstep(.25,1.07,illumination);
	vec3 shadow = mix(vec3(.048,.134,.62),vec3(.22,.28,.97),smoothstep(.28,.81,y));
	shadow += vec3(.23,.09,.058)*glow*glow;
	vec3 pearl = mix(vec3(1.26,1.14,1.62),vec3(3.1,1.33,.96),glow);
	vec3 color = mix(shadow,pearl,light*light);
	color += vec3(.91,.57,.22)*smoothstep(.67,1.,illumination)*y;
	ALBEDO = mix(color,air(dir,glow),.13+age*.61);
	float edge = smoothstep(.18,.65,y)*(1.-smoothstep(.92,1.,y));
	edge *= smoothstep(.02,.22,UV.x)*(1.-smoothstep(.78,.98,UV.x));
	float fade = smoothstep(33.,78.,lens)*(1.-smoothstep(.60,.95,elevation));
	float sampled = textureLod(depth,SCREEN_UV,.0).x;
	vec4 pos = INV_PROJECTION_MATRIX*vec4(SCREEN_UV*2.-1.,sampled,1.);
	fade *= smoothstep(.0,clamp(lens*.20,9.,42.),dot(ray,INV_VIEW_MATRIX[2].xyz)-pos.z/max(.00001,pos.w));
	ALPHA = clamp(cloudy.a*edge*fade,0.,1.);
}
