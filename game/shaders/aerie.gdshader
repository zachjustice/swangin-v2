shader_type sky;

uniform vec3 sun;
uniform vec3 light;
uniform sampler2D high_sun : filter_linear, repeat_disable;
uniform sampler2D low_sun : filter_linear, repeat_disable;
uniform sampler2D ridge : source_color, filter_linear_mipmap, repeat_disable;

// The painted valley is a strip, not a full sphere. Overlap the ends
// across the rear meridian and fade into clear air at the poles.
vec3 valley(vec2 uv, vec3 air) {
	vec2 p = vec2(.92 * fract(uv.x + .66), (uv.y - .5) * 1.54 + .456);
	float lod = AT_CUBEMAP_PASS ? 1.5 : .0;
	vec3 scene = textureLod(ridge, p, lod).rgb;
	if (p.x < .08) {
		vec3 end = textureLod(ridge, p + vec2(.92, .0), lod).rgb;
		scene = mix(end, scene, smoothstep(.0, .08, p.x));
	}
	float luma = dot(scene, vec3(.213, .715, .072));
	// Keep the snowy ridges cool and tint the bright, west-facing clouds.
	vec3 sunset = mix(vec3(.22, .13, .26), vec3(1.66, .73, .30), luma);
	scene = mix(scene, sunset, light.x);
	scene = mix(scene, vec3(.045,.12,.25) * (luma+.035), light.y);
	scene = mix(scene, scene * vec3(.91,1.11,.84) + vec3(.058,.051,.019), light.z);
	float band = smoothstep(.0, .15, p.y) * (1. - smoothstep(.79, .99, p.y));
	return mix(air, scene, band);
}

void sky() {
	vec3 d = EYEDIR;
	float azimuth = atan(d.x, -d.z) / TAU;
	// Rotate the linear EXRs with the key light while the terrain stays put.
	vec2 uv = vec2(fract(azimuth - atan(sun.x, -sun.z) / TAU + .5), SKY_COORDS.y);
	float high = smoothstep(.325, .656, sun.y);
	vec3 radiance = mix(texture(low_sun, uv).rgb, texture(high_sun, uv).rgb, high);
	vec3 gain = mix(vec3(.153, .125, .112), vec3(.216, .106, .064), light.x);
	gain = mix(gain, vec3(.018, .029, .044), light.y);
	gain = mix(gain, vec3(.151, .149, .104), light.z);
	radiance *= gain;
	vec3 haze = mix(vec3(.39,.58,.60), vec3(.80,.39,.23), light.x);
	haze = mix(haze, vec3(.056,.12,.21), light.y);
	vec3 air = mix(haze, radiance, smoothstep(.0, .58, d.y));
	vec3 landscape = valley(vec2(azimuth, SKY_COORDS.y), air);
	// Use the probe for indirect lighting, with a little terrain bounce.
	// Compress the bright horizon in the view so distant grips stand out.
	vec3 sky = AT_CUBEMAP_PASS ? mix(landscape, radiance, .79)
			: mix(landscape, radiance / (1. + radiance), .23);
	float alignment = dot(d, sun);
	float glow = max(.0, alignment);
	vec3 halo = mix(vec3(.99,.76,.42), vec3(.21,.41,.61), light.y);
	sky += halo * (.25*pow(glow,14.) + .73*pow(glow,138.));
	if (!AT_CUBEMAP_PASS) {
		// Direct shadowed sunlight already supplies the specular highlight.
		float disc = smoothstep(.99939,.99955,alignment);
		sky = mix(sky, mix(vec3(5.,4.3,3.2),vec3(1.3,1.6,2.),light.y), disc);
	}
	COLOR = sky;
}
