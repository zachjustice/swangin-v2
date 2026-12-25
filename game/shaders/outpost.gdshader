shader_type spatial;
render_mode cull_disabled, specular_disabled;
#include "res://shaders/sunlit.gdshaderinc"

#include "res://shaders/shelter.gdshaderinc"
#include "res://shaders/clear_view.gdshaderinc"

uniform sampler2D standards : filter_linear_mipmap_anisotropic, repeat_disable;
uniform float wind = 1.;
uniform float fire = 1.;
uniform float dusk = .0;
instance uniform float bounce = .0;
instance uniform float crest = .0;
instance uniform float phase = 0.;
instance uniform vec2 brush_wind = vec2(0.);
instance uniform vec2 hem = vec2(0.);
instance uniform vec3 dye : source_color = vec3(.72,.39,.12);
varying vec3 local;
varying flat float kind;
varying float foreground;

void vertex() {
	kind = round(UV.x);
	local = VERTEX;
	foreground = .0;
	if (shelter) {
		// Support the roof on the same side of the cut as its posts.
		vec3 post = clamp(local,vec3(-1.58,-.1,-.789),vec3(1.57,3.4,.795));
		vec3 bearing = mix(local,post,smoothstep(1.67,2.07,local.y));
		foreground = dot(cut_plane,MODEL_MATRIX*vec4(bearing,1.));
	}
	if (kind == 11.) {
		float drift = (TIME*wind+phase)*1.67;
		VERTEX.x += sin(2.*drift+VERTEX.y*5.+VERTEX.x)*.052*UV.y;
		VERTEX.z += sin(3.*drift+VERTEX.x*9.+VERTEX.y)*.034*UV.y;
	}
	if (kind == 5.) {
		float t = TIME*wind+phase;
		float q = UV.y;
		float drift = 2.12*t - q*5.26;
		float gust = 4.03*t - q*11.3 + VERTEX.x*.48;
		float sail = .34+.11*sin(.68*t+.41*VERTEX.x);
		// Wear the valley side faster. Cut the centre from some hems.
		float side = local.x-.106*q;
		float torn = max(.0,.68*abs(hem.x)+side*hem.x)
				+hem.y*(1.-smoothstep(.013,.53,abs(side+.04)));
		// Ease tension up the cloth to prevent gusts from inverting short hems.
		VERTEX.y += q*q*(1.12-.12*q)*min(torn,1.03);
		VERTEX.z += q*q*(.15*hem.x+.13*hem.y)*sin(side*5.1+t*.94);
		VERTEX.z += q*(sail*(.73+.54*sin(drift))+.069*sin(gust));
		VERTEX.x += q*(.21*sin(drift*.76)+.065*cos(gust)-sail);
		VERTEX.y += q*(sail*1.16+.11*cos(drift)+.061*cos(gust));
		NORMAL.y += q*(.33*cos(drift)+.17*cos(gust));
		// Bend around the seam at constant length. Rotate normals with each curl.
		if (dot(brush_wind,brush_wind)>.0) {
			vec2 swing = brush_wind*q;
			float lift = 1.-sqrt(max(.0,1.-dot(swing,swing)));
			VERTEX += vec3(swing.x,lift,swing.y)*q*4.47;
			vec2 axis = normalize(brush_wind);
			float sine = min(.94,length(swing)*1.72);
			float cosine = sqrt(1.-sine*sine);
		}
		NORMAL = normalize(NORMAL);
	}
}

void fragment() {
	if (kind==5. && covers_climber(VERTEX,FRAGCOORD.xy)) {
		discard;
	}
	if (shelter || pole_fade > .0) {
		float mask = max(pole_fade,cutaway(foreground));
		if (mask>.0 && fract(52.982*fract(dot(FRAGCOORD.xy,vec2(.06711,.00584))))<mask) {
			discard;
		}
	}
	vec3 tint = clamp(COLOR.rgb,vec3(.0),vec3(1.));
	vec3 bronze = vec3(.111,.164,.157);
	vec3 paint = tint;
	vec3 glow = vec3(.0);
	if (kind<=2.) {
		paint = mix(vec3(.282,.107,.049),vec3(.738,.39,.167),tint.r);
	} else if (kind==3.) {
		paint = bronze;
	} else if (kind==5.) {
		// Stripes and crest bend with the cloth, including its torn hem.
		float v = UV.y;
		float u = .5+(local.x/1.397+.096*sin(v*5.)*v)/(1.-.109*sin(v*3.4));
		float trim = 1.-smoothstep(.012,.019,abs(v-.738));
		paint = mix(dye,vec3(.99,.66,.29),trim);
		if (crest>.5) {
			vec2 mark_uv = vec2((crest-1.+clamp(u,.003,.997))*.25,v);
			vec3 print_color = crest==3. ? bronze : vec3(1.,.87,.61);
			paint = mix(paint,print_color,texture(standards,mark_uv).r);
		}
		glow = paint*.21;
	} else if (kind==6.) {
		paint = mix(vec3(.312,.311,.272),vec3(.783,.664,.484),tint.r);
	} else if (kind==8. || kind==11.) {
		paint = mix(vec3(.03,.174,.139),vec3(.34,.54,.17),smoothstep(.01,.36,tint.g));
	} else if (kind==4. || kind==9. || kind==10.) {
		float flicker = .91+.06*sin(TIME*wind*4.3+local.x+phase);
		paint = vec3(.273,.133,.036);
		glow = (kind==9. ? dusk : fire)*flicker*vec3(1.47,.61,.132);
	}
	ALBEDO = paint;
	EMISSION = glow + paint*vec3(.271,.135,.034)*bounce*dusk*smoothstep(.057,.48,local.z);
}
