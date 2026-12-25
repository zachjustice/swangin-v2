shader_type spatial;
render_mode diffuse_burley;

instance uniform float spool;
instance uniform float slack;
instance uniform float lift;
instance uniform float occlusion = 0.0;
instance uniform bool local_hero = false;
varying float lengthwise;
varying vec3 sightline;

void vertex() {
	lengthwise = VERTEX.y+.5;
	// Fit the grip to the palm. Widen the distant rope to preserve its silhouette.
	if (local_hero) {
		VERTEX.xz *= 1.+.266*smoothstep(.16,1.15,lengthwise*spool);
	}
	VERTEX += (inverse(mat3(MODEL_MATRIX)) * vec3(0.,-slack,0.)) * sin(PI*lengthwise);
	sightline = (MODELVIEW_MATRIX*vec4(VERTEX,1.)).xyz;
}

void fragment() {
	float fade = occlusion;
	if (!local_hero) {
		fade = max(fade,1.-smoothstep(.56,3.21,-sightline.z));
		fade = max(fade,.88*(1.-smoothstep(.38,1.02,length(sightline.xy+vec2(.7,1.14))))
			*(1.-smoothstep(4.4,7.2,-sightline.z)));
	}
	if (fade > .001 && fract(52.982*fract(dot(FRAGCOORD.xy,vec2(.06711,.00584))))<fade) {
		discard;
	}
	float strands = (UV.x*3. + lengthwise*spool*7.5) * TAU;
	float braid = .5+.5*sin(strands);
	float wick = 1. - smoothstep(.06,.5,fwidth(strands)*.14);
	ALBEDO = mix(vec3(.021,.013,.008),vec3(.175,.11,.059),mix(.44,smoothstep(.07,.64,braid),wick));
	if (!local_hero) {
		ALBEDO = vec3(.064,.049,.041);
	}
	bool binding = lengthwise*spool<.18 || (1.-lengthwise)*spool < .16;
	if (binding) {
		ALBEDO = vec3(.26,.134,.048);
		METALLIC = .48;
	}
	ROUGHNESS = binding ? .24 : .64;
	float rim = 1.-abs(dot(NORMAL,VIEW));
	EMISSION = ALBEDO * (.05+.16*lift)+vec3(.26,.19,.117)*pow(max(rim,.0),3.);
	if (local_hero) {
		EMISSION += vec3(.071,.042,.018) * (.51+lengthwise*.39+lift*.2);
		EMISSION += vec3(.23,.152,.068) * smoothstep(.41,.93,rim);
	}
}
