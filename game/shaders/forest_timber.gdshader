shader_type spatial;
render_mode specular_disabled;
#include "res://shaders/sunlit.gdshaderinc"
#include "res://shaders/forest_dapple.gdshaderinc"

uniform sampler2D timber : filter_linear_mipmap, repeat_enable;
uniform sampler2D root_mask : filter_linear_mipmap, repeat_disable;
instance uniform vec2 contact_origin = vec2(.5);
varying vec3 local;

void vertex() {
	local = VERTEX;
	sunlight_plane = project_canopy((MODEL_MATRIX*vec4(VERTEX,1.)).xyz);
}

void fragment() {
	vec4 tint = clamp(COLOR,vec4(0.),vec4(1.));
	float streak = textureLod(timber,UV,max(3.15,log2(max(1.,length(fwidth(UV))*768.)))).g;
	vec3 base;
	if (tint.g>.84) {
		base = vec3(.082,.135,.145);
	} else if (tint.g>.5) {
		base = vec3(.84,.53,.23);
	} else if (tint.g>.2) {
		// The deck atlas stores the contact shadow under roots and ferns.
		vec2 contact_uv = contact_origin + local.xz*vec2(.5,1.)/10.5;
		float shade = texture(root_mask,contact_uv).r;
		base = mix(vec3(.68,.332,.128),vec3(.91,.586,.247),tint.b);
		base *= (.51+.49*shade)*(.84+.16*tint.a);
		base *= .83 + .18*smoothstep(.31,.36,streak) + .1*smoothstep(.41,.45,streak);
	} else if (tint.g>.06) {
		base = vec3(.91,.58,.264);
	} else {
		base = mix(vec3(.32,.121,.063),vec3(.56,.267,.111),tint.b);
		base *= .82+.2*smoothstep(.31,.39,streak);
	}
	vec3 normal = mat3(INV_VIEW_MATRIX)*NORMAL;
	ALBEDO = base*(.39+.61*tint.r);
	EMISSION = ALBEDO * solar_color * .13 * dapple(normal);
}
