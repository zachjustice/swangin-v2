shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx, cull_disabled;
#include "res://shaders/surface.gdshaderinc"

instance uniform vec4 sunset = vec4(0.);
varying vec3 p;
varying vec3 facing;
varying float pasture;

void vertex() {
	p = VERTEX;
	facing = NORMAL;
	pasture = step(2.,UV.x);
}

void fragment() {
	// MSAA extrapolates colour on thin strata. Blend toward the cut plane to prevent streaks.
	vec3 plane = cross(dFdx(p),dFdy(p));
	plane *= inversesqrt(max(.000000001,dot(plane,plane)));
	plane *= sign(dot(plane,facing));
	vec3 face = mix(clamp(facing,vec3(-1.),vec3(1.)),plane,.79);
	float up = max(.0,face.y);
	float grass = max(pasture,smoothstep(.65,.76,up));
	vec3 cliff = mix(vec3(.151,.199,.219),vec3(.39,.369,.311),smoothstep(.023,.49,COLOR.r));
	vec3 surface = mix(cliff,vec3(.224,.41,.162),grass);
	ALBEDO = surface*(.56+.44*smoothstep(-54.,.0,p.y));
	// Blue air gathers on the shaded foot of the watchtower cliff.
	if (sunset.w > 0.) {
		float shade = 1.-smoothstep(-.38,.41,dot(face,sunset.xyz));
		float depth = 1.-smoothstep(-24.,-1.,p.y);
		float mist = sunset.w*shade*(.09+.91*depth);
		EMISSION = mist*(vec3(.015,.056,.096)+ALBEDO*vec3(.0,.063,.139));
	}
	vec2 wall = abs(face.x)>abs(face.z) ? p.zy : p.xy;
	vec2 uv = abs(face.y)>.65 ? p.xz : wall;
	surface_detail(grass>.5 ? MOSS_MAP : STONE_MAP,uv*.11,VERTEX,.82,.0,NORMAL,ROUGHNESS);
}
