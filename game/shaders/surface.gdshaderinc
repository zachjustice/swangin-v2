global uniform sampler2DArray surface_maps : filter_linear_mipmap, repeat_enable;
const float BARK_MAP = 0.;
const float TIMBER_MAP = 1.;
const float MOSS_MAP = 2.;
const float STONE_MAP = 3.;
const float IRON_MAP = 4.;
const float CLOTH_MAP = 5.;
const float WEAR_MAP = 6.;
const float WATER_MAP = 7.;

void surface_detail(float layer, vec2 uv, vec3 position, float depth, float roughness_bias,
		inout vec3 n, out float roughness) {
	vec3 detail = texture(surface_maps,vec3(uv,layer)).rgb;
	roughness = clamp(detail.b + roughness_bias,.09,.98);
	vec2 xy = detail.rg * 2. - 1.;
	float z = sqrt(max(.001,1.-dot(xy,xy)));

	vec3 dx = dFdx(position);
	vec3 dy = dFdy(position);
	vec2 u = dFdx(uv);
	vec2 v = dFdy(uv);
	vec3 t = dx*v.y - dy*u.y;
	vec3 b = dy*u.x - dx*v.x;
	vec2 scale = inversesqrt(max(vec2(dot(t,t),dot(b,b)),vec2(1e-16)));
	vec2 slope = xy * scale * sign(u.x*v.y-u.y*v.x);
	vec3 offset = t*slope.x + b*slope.y;
	n = normalize(n*z + (offset - n*dot(offset,n))*depth);
}
