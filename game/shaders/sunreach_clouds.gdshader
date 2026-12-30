shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled, shadows_disabled;

uniform sampler2D breakers : filter_linear_mipmap, repeat_enable;
uniform vec3 sun;
uniform float breeze;

#include "res://shaders/sunreach_air.gdshaderinc"

varying vec3 point;
varying vec2 location;

void vertex() {
	float r = length(VERTEX.xz);
	float stretch = max(.0,(r-106.)/111.);
	VERTEX.xz *= 1.+2.85*stretch*stretch*stretch;
	VERTEX.x -= 21.;
	location = VERTEX.xz/660.+vec2(.00053,.00021)*breeze;
	float level = textureLod(breakers,location,min(6.,3.35+stretch*2.8)).r;
	VERTEX.y = level*25.-82.;
	point = VERTEX;
}

void fragment() {
	ALBEDO = cloud_color(point,CAMERA_POSITION_WORLD,location,breakers,sun);
}
