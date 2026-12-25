shader_type sky;

uniform vec3 sun;
uniform vec3 light;

// A high sunlit bank, a cool underside and a few ribbons of scud. Each
// cell closes before its edge so looking all the way around stays seamless.
vec2 clouds(vec2 uv, float count, float seed) {
	float index = floor(uv.x * count);
	float size = .47 + .49 * fract(index * .618 + seed);
	vec2 p = vec2(fract(uv.x * count) - .5, uv.y - .34 * sin(index * 17. + seed)) / size;
	float offset = sin(index * 7.8 + seed);
	p.x *= offset < .0 ? -1. : 1.;
	p.y *= 1.24+.39*offset;
	p.y += p.x*(.11*p.x-.04*offset);
	float cap = length(p - vec2(-.058 + offset*.059,.123)) - (.205 + .039*offset);
	float lobe = length(p - vec2(.153,.062)) - .143;
	float curl = length(p - vec2(-.24,.041)) - .113;
	float base = length(p * vec2(.30,1.)) - .127;
	float edge = max(-p.y - .071, min(min(cap, curl), min(lobe, base)));
	float wisp = length((p-vec2(.157,-.079))*vec2(.185,.94))-(.024-.012*offset);
	float shade = max(-p.y - .052, min(base+.046,min(lobe+.06,curl+.05)));
	float silhouette = max(1.-smoothstep(.0,.01,edge),.62*(1.-smoothstep(.0,.018,wisp)));
	return vec2(silhouette,1.-smoothstep(.0,.015,shade));
}

// Distant blue ridges behind the closer pine silhouettes. Integer harmonics
// close the skyline around the camera without a visible seam.
float ridge(float a) {
	return .061 + .038*sin(a*7.) + .028*sin(a*13.) + .018*sin(a*23.)
			+ .009*sin(a*51.) + .004*sin(a*86.);
}

void sky() {
	vec3 d = EYEDIR;
	float u = fract(atan(d.x, -d.z) / TAU + .27);
	vec3 horizon = mix(vec3(.97,.87,.65), vec3(1.,.49,.25), light.x);
	vec3 blue = mix(vec3(.15,.51,.69), vec3(.47,.31,.46), light.x);
	blue = mix(blue, vec3(.43,.77,.71), light.z);
	horizon = mix(horizon, vec3(.13,.25,.36), light.y);
	blue = mix(blue, vec3(.013,.045,.11), light.y);
	vec3 sky = mix(horizon, blue, smoothstep(-.12,.49,d.y));
	sky = mix(sky, vec3(.32,.54,.52) * (1. - .76 * light.y), smoothstep(.0,.36,-d.y));
	// Keep a soft pool of light around the disc at dusk and moonrise.
	float alignment = dot(d,sun);
	float glow = max(.0,alignment);
	vec3 halo = mix(vec3(.99,.76,.42),vec3(.21,.41,.61),light.y);
	sky = mix(sky,halo,.18*pow(glow,14.)+.45*pow(glow,138.));
	float disc = smoothstep(.99856,.99872,alignment);
	sky = mix(sky,mix(vec3(1.,.94,.76),vec3(.88,.96,1.),light.y),disc);
	vec2 cloud = max(clouds(vec2(u,(d.y-.21)*3.8),12.,4.2),
			clouds(vec2(fract(u+.056),(d.y-.49)*3.1),7.,5.1));
	vec3 cream = mix(vec3(1.,.945,.817), vec3(1.,.68,.41), light.x);
	vec3 cloud_light = mix(cream,vec3(.13,.23,.34),light.y);
	vec3 shadow = mix(blue,vec3(.73,.45,.39),light.x);
	cloud_light = mix(cloud_light,shadow,cloud.y*.28);
	sky = mix(sky,cloud_light,cloud.x*(.9-.23*light.y));
	float line = ridge(u*TAU);
	vec3 peaks = mix(vec3(.42,.68,.68), vec3(.50,.31,.35), light.x);
	peaks = mix(peaks,vec3(.092,.16,.24),light.y);
	float haze = smoothstep(-.04,.16,d.y);
	COLOR = mix(sky,peaks,(.39+.32*haze)*(1.-smoothstep(line-.002,line+.002,d.y)));
}
