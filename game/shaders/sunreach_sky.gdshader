shader_type sky;

uniform sampler2D breakers : filter_linear_mipmap, repeat_enable;
uniform vec3 sun;
uniform float breeze;

#include "res://shaders/sunreach_air.gdshaderinc"

void sky() {
	vec3 ray = EYEDIR;
	float glow = max(.0,dot(ray,sun));
	vec3 color = air(ray,glow);
	if (!AT_CUBEMAP_PASS) {
		if (ray.y>.025) {
			vec2 high = ray.xz/(ray.y+.076);
			vec2 st = mat2(vec2(.048,-.07),vec2(.018,.19))*high;
			st.x += breeze*.00052;
			float wisp = textureLod(breakers,st,.5).a+.21*textureLod(breakers,st*1.48,.8).a;
			float veil = smoothstep(.73,.97,wisp)*smoothstep(.065,.26,ray.y)*(1.-smoothstep(.39,.9,ray.y));
			color += vec3(.09,.13,.24)*veil;
		}
		color += vec3(6.9,5.5,3.1)*smoothstep(.99955,.99967,glow);
	}
	COLOR = color;
}
