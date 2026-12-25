shader_type spatial;
render_mode unshaded, fog_disabled, shadows_disabled, blend_add, depth_draw_never, depth_test_disabled, cull_disabled;

uniform sampler2D scene_depth : hint_depth_texture, filter_nearest, repeat_disable;
uniform vec3 sunlight;
uniform float gain = 1.0;
uniform float moon = 0.;
uniform vec3 tint : source_color = vec3(1.0);
varying flat vec2 light_uv;
varying flat float visibility;

void vertex() {
	POSITION = vec4(VERTEX.xy, 1., 1.);
	vec4 light = PROJECTION_MATRIX * VIEW_MATRIX * vec4(sunlight, 0.);
	light_uv = .5 + .5 * light.xy / max(.001, light.w);
	visibility = smoothstep(.22, .67, light.w);
}

// Angular gaps between clumps of overhead leaves.
float clumps(float x) {
	vec2 r = fract((floor(x) + vec2(.0, 1.)) * .1031);
	r *= r + 33.33;
	vec2 v = fract((r + r) * r);
	return mix(v.x, v.y, smoothstep(.0, 1., fract(x)));
}

float openness(vec2 uv) {
	float depth = textureLod(scene_depth, uv, .0).r;
	vec2 inside = min(uv, 1.-uv);
	float valid = smoothstep(-.013, .035, min(inside.x, inside.y));
	return mix(.61, 1. - smoothstep(.0003, .0042, depth), valid);
}

void fragment() {
	vec2 towards = light_uv-SCREEN_UV;
	vec2 ray = towards * vec2(VIEWPORT_SIZE.x/VIEWPORT_SIZE.y, 1.);
	float r = length(ray);
	float area = 1. - smoothstep(.10, 1.22, r);
	float amount = 0.;
	if (visibility * area > .001) {
		// Integrate open ray segments. Shafts need visible sky near the sun. Full
		// cover leaves haze.
		float jitter = fract(52.982*fract(dot(FRAGCOORD.xy, vec2(.06711,.00584))));
		float sky = 0.;
		float source = 0.;
		for (int i=0; i<16; i++) {
			vec2 uv = SCREEN_UV + towards * ((float(i)+jitter)*.0625);
			float value = openness(uv);
			sky += value;
			source += (i >= 11) ? value : 0.;
		}
		sky *= .0625;
		source *= .2;
		vec2 dir = ray / max(.0001, r);
		float angle = dir.x * .81 + dir.y * .586;
		float holes = clumps(angle * 14. + sin(TIME*.6) * .15);
		float bits = clumps(angle * 29. + sin(TIME*.83) * .21);
		float dust = clumps(angle * 63. + TIME*.084);
		float beam = (.63*holes+.29*bits+.08*dust);
		beam = smoothstep(.27, .86, beam) * smoothstep(.0,.16,r);
		// Keep the sharp shafts through branches. In open sky the sun
		// scatters more evenly and the moon has a smooth halo.
		beam *= 1. - mix(.59, 1., moon) * smoothstep(.70, .99, sky);
		float aureole = .25 * exp(-r*4.1) + .24 * exp(-r*r*124.);
		float depth = textureLod(scene_depth,SCREEN_UV,0.).r;
		float weight = 1. - .88 * smoothstep(.0018,.011,depth);
		weight *= 1. - smoothstep(.011,.039,depth);
		// Limit glare on near silhouettes so the full halo builds behind them.
		amount = aureole * (.084 + .91*source) * mix(.125, 1., weight);
		amount += weight * area * (.039*sky + (.167*beam) * (.09+.91*source));
		amount += weight * area * area * (.08 * beam + .026) * sky;
	}
	ALBEDO = tint * amount * visibility * gain;
	ALPHA = 1.;
}
