shader_type spatial;
render_mode unshaded, fog_disabled, shadows_disabled, depth_draw_never, depth_test_disabled, cull_disabled;

uniform sampler2D scene_depth : hint_depth_texture, filter_nearest, repeat_disable;
uniform sampler2D cloud : filter_linear_mipmap, repeat_enable;
uniform vec3 axis;
uniform vec3 pool;

void vertex() {
	POSITION = vec4(VERTEX.xy,1.,1.);
}

vec3 crossing(vec3 eye, vec3 direction, float stretch, float limit, float radius) {
	vec3 offset = eye-axis*(.905*dot(eye,axis));
	float mid = -dot(offset,direction)*stretch*stretch;
	vec3 closest = offset+direction*mid;
	float r2 = dot(closest,closest)/(radius*radius);
	float width = 1.67*radius*stretch;
	float path = smoothstep(-width,width,limit-mid)-smoothstep(-width,width,3.-mid);
	return vec3(mid,r2,path*smoothstep(4.,19.,min(limit,mid)));
}

float opening(vec3 eye, vec3 ray, vec3 hit) {
	if (hit.z<=.0 || hit.y>8.) {
		return .0;
	}
	vec3 at = eye+ray*hit.x;
	vec2 plane = at.xz-at.y*(axis.xz/axis.y);
	float height = dot(at,axis);
	vec2 gust = TIME*vec2(.0028,.0014);
	vec2 field = vec2(at.x+.63*at.z,height)*.037;
	vec3 air = textureLod(cloud,field-gust,2.61).rgb;
	vec2 shift = (air.rb-.5)*.014;
	vec3 crown = textureLod(cloud,plane*.059+vec2(.17,.73)+shift,3.84).rgb;
	float canopy = textureLod(cloud,plane*.093+vec2(.4,.47)-shift,3.36).b;
	float slit = smoothstep(.261,.794,crown.r*.64+crown.b*.12+.24*canopy);
	float bough = smoothstep(-3.8,1.9,dot(plane,vec2(.47,.87)));
	float core = exp2(-hit.y*1.47)*(.12+.83*slit)*(.28+.72*bough);
	float fringe = exp2(-hit.y*.57)*(.089+.069*slit)*(1.-smoothstep(4.,8.,hit.y));
	float lift = smoothstep(-14.,24.,height);
	float humidity = .41+.66*air.r+.19*air.b;
	float outside = length(eye-axis*dot(eye,axis));
	float inside = .32+.68*smoothstep(2.,13.,outside);
	return (core+fringe)*hit.z*inside*humidity*(.21+.79*lift);
}

float clearing(vec3 origin, vec3 ray, vec3 hit) {
	if (hit.z<=.0 || hit.y>6.) {
		return .0;
	}
	vec3 at = origin+ray*hit.x;
	vec2 uv = (at.xz+at.y*vec2(.38,.63))*.019;
	vec3 gap = textureLod(cloud,uv,3.68).rgb;
	float falloff = exp2(-hit.y*1.09)*(1.-smoothstep(3.,6.,hit.y));
	return hit.z*falloff*(.17+.51*gap.r+.29*gap.b);
}

vec4 sunbreak(vec3 origin, vec3 ray, float limit) {
	float alignment = dot(ray,axis);
	vec3 direction = ray-axis*(.905*alignment);
	float stretch = inversesqrt(dot(direction,direction));
	vec3 main_gap = crossing(origin-pool-axis*22.7,direction,stretch,limit,3.9);
	float front = opening(origin-pool,ray,main_gap);
	vec3 north = crossing(origin-vec3(6.,24.,-78.),direction,stretch,limit,10.8);
	vec3 south = crossing(origin-vec3(-12.,26.,81.),direction,stretch,limit,9.4);
	float rear = clearing(origin,ray,north)+clearing(origin,ray,south);
	float sunward = smoothstep(-.72,.96,alignment);
	float gain_view = .44+.56*sunward*sunward;
	float near_light = .347*front*gain_view;
	float far_light = .106*rear*gain_view;
	float altitude = dot(origin-pool+ray*main_gap.x,axis);
	float flash = smoothstep(26.,42.,altitude)*smoothstep(.74,.89,alignment);
	vec4 sunlight = vec4(1.87,1.22,.617,1.)+vec4(9.84,5.87,1.92,.69)*flash;
	return sunlight*near_light+vec4(1.11,1.064,.919,1.)*far_light;
}

vec4 bank(vec3 origin, vec3 ray, float limit, float radius) {
	vec3 eye = origin*vec3(1.,1.38,1.);
	vec3 dir = ray*vec3(1.,1.38,1.);
	float a = dot(dir,dir);
	float b = dot(eye,dir);
	float c = dot(eye,eye)-radius*radius;
	float delta = b*b-a*c;
	float travel = (sqrt(max(.0,delta))-b)/a;
	float close = smoothstep(18.,64.,travel)*smoothstep(.0,1200.,delta);
	vec3 p = origin+ray*travel;
	float visible = close*smoothstep(-21.,24.,limit-travel)*(1.-smoothstep(26.,56.,p.y));
	if (visible<=.0) {
		return vec4(.0);
	}
	vec2 drift = TIME*vec2(.00119,.00051);
	vec2 plane = radius*p.xz/max(.48*radius,radius-1.38*p.y);
	vec3 hills = textureLod(cloud,plane*.00246-drift,3.18).rgb;
	vec2 uv = plane*.0073-drift*2.14+(hills.rb-.5)*.052;
	vec3 puff = textureLod(cloud,uv,1.76).rgb;
	float density = .46*puff.r+.42*hills.r+.12*puff.b;
	float top = p.y+34.-radius*.167-108.*(hills.r-.5)-28.*(puff.r-.5);
	float depth = smoothstep(43.,154.,-p.y);
	float body = (1.-smoothstep(-28.,15.,top))*(1.-smoothstep(74.,164.,-p.y));
	body *= 1.-.77*smoothstep(-39.,21.,p.y);
	float billow = smoothstep(.38,.74,.66*hills.r+.34*puff.r);
	float opacity = body*(.011+.443*smoothstep(.36,.755,density))*(.28+.72*billow);
	float rim = smoothstep(.36,.68,puff.g*.47+hills.g*.53);
	vec3 dark = mix(vec3(.107,.235,.289),vec3(.062,.149,.193),depth);
	vec3 light = mix(vec3(.845,.964,1.05),vec3(.343,.57,.64),depth);
	vec3 tint = mix(dark,light,.04+.77*rim+.19*smoothstep(-28.,8.,top));
	return vec4(tint,visible*opacity);
}

void fragment() {
	float depth = textureLod(scene_depth,SCREEN_UV,.0).r;
	vec4 clip = INV_PROJECTION_MATRIX*vec4(SCREEN_UV*2.-1.,depth,1.);
	vec3 ray = mat3(INV_VIEW_MATRIX)*normalize(clip.xyz);
	float limit = length(clip.xyz)/max(clip.w,.00001);
	vec3 origin = CAMERA_POSITION_WORLD;
	vec4 mist = vec4(.0);
	float clouds = smoothstep(18.,36.,limit)*(1.-smoothstep(.36,.68,ray.y));
	if (clouds>.0) {
		vec4 far_bank = bank(origin,ray,limit,189.);
		vec4 near_bank = bank(origin,ray,limit,97.);
		mist = mix(vec4(far_bank.rgb*far_bank.a,far_bank.a),vec4(near_bank.rgb,1.),near_bank.a)*clouds;
	}
	vec4 light = sunbreak(origin,ray,limit);
	vec4 air = mist*(1.-light.a)+light;
	ALBEDO = air.rgb/max(.0001,air.a);
	ALPHA = air.a;
}
