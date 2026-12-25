shader_type spatial;
render_mode specular_disabled;
#include "res://shaders/sunlit.gdshaderinc"

void fragment() {
	ALBEDO = vec3(.79,.48,.22) * (.4 + .6*COLOR.r);
}
