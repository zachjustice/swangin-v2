shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
#include "res://shaders/surface.gdshaderinc"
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
	float streak = texture(timber,UV).g;
	vec3 base;
	if (tint.g>.84) {
		base = vec3(.082,.135,.145);
	} else if (tint.g>.5) {
		base = vec3(.84,.53,.23);
	} else if (tint.g>.2) {
		// The deck atlas stores the contact shadow under roots and ferns.
		vec2 contact_uv = contact_origin + local.xz*vec2(.5,1.)/10.5;
		float shade = texture(root_mask,contact_uv).r;
		base = mix(vec3(.46,.235,.093),vec3(.72,.458,.212),tint.b);
		base *= (.51+.49*shade)*(.84+.16*tint.a);
	} else if (tint.g>.06) {
		base = vec3(.91,.58,.264);
	} else {
		base = mix(vec3(.32,.121,.063),vec3(.56,.267,.111),tint.b);
	}
	bool metal = tint.g>.84;
	if (!metal) {
		base *= clamp(.23+2.*streak,.36,1.35);
	}
	vec3 normal = mat3(INV_VIEW_MATRIX)*NORMAL;
	ALBEDO = base*(.39+.61*tint.r);
	EMISSION = ALBEDO * solar_color * .13 * dapple(normal);
	METALLIC = metal ? .72 : .0;
	surface_detail(metal ? IRON_MAP : TIMBER_MAP,UV,VERTEX,.82,.0,NORMAL,ROUGHNESS);
}
