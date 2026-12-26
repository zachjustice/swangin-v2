shader_type spatial;
render_mode unshaded, cull_disabled, blend_mix, depth_draw_never, shadows_disabled;

// One fixed mesh holds sprite seeds. Integrate from spawn time to keep trajectories
// independent of frame rate.
uniform sampler2D flecks : filter_linear_mipmap, repeat_enable;
instance uniform vec2 turn = vec2(1.,.0);
instance uniform float age = 2.;
instance uniform float force = 1.;
instance uniform float dust = .0;
instance uniform vec3 impulse = vec3(.0,1.,.0);
varying vec3 tone;
varying vec3 opacity;

void vertex() {
	vec3 direction = VERTEX;
	direction.xz = mat2(turn,vec2(-turn.y,turn.x))*direction.xz;
	float duration = (.23+.42*COLOR.r)*mix(.65,1.,force);
	float a = clamp(age/duration,.0,1.);
	float t = age*force;
	float haze = float(COLOR.b>mix(.885,.36,dust));
	vec3 drive = direction*(.19+.81*COLOR.g);
	vec3 lateral = direction-impulse*dot(direction,impulse);
	drive += .69*lateral*(1.-haze);
	drive += impulse*(.49+1.37*haze);
	drive.y += .23+.13*haze;
	drive *= mix(8.1,1.72,haze);
	if (dust>.5) {
		// The dust skims the boards. Heavier flecks kick away from the surface.
		drive = lateral*(3.36+5.86*COLOR.g);
		drive += impulse*mix(1.3+2.9*COLOR.r,.24+.83*COLOR.g,haze);
	}
	float drag = mix(3.4,5.28,haze);
	float time = (1.-exp(-drag*t))/drag;
	float g = mix(6.9,.08,haze);
	vec3 displacement = drive*time + vec3(.0,-g*t*t,.0);
	vec3 center = MODELVIEW_MATRIX[3].xyz+(VIEW_MATRIX*vec4(displacement,.0)).xyz;
	vec3 velocity = (VIEW_MATRIX*vec4(drive*exp(-drag*t)-vec3(.0,2.*g*t,.0),.0)).xyz;
	vec2 tangent = normalize(velocity.xy+vec2(.0,.0001));
	vec2 right = vec2(-tangent.y,tangent.x);
	vec2 corners = 2.*UV - 1.;
	float radius = mix(.008+(.009+.006*dust)*COLOR.a,.152+.139*COLOR.a,haze);
	radius *= mix(.76,1.25,force)*mix(1.-.66*a,.75+.91*a,haze);
	float arc = mix(min(.124,length(velocity.xy)*.019),.0,haze)*(1.-.61*dust);
	center.xy += (corners.x*right*radius+corners.y*tangent*(radius+arc)) * (1.-step(.999,a));
	POSITION = PROJECTION_MATRIX*vec4(center,1.);
	vec3 ash = mix(vec3(.59,.41,.238),mix(vec3(.27,.18,.08),vec3(.84,.60,.31),COLOR.a),dust);
	vec3 steel = mix(vec3(1.44,.258,.043),vec3(2.4,1.18,.46),COLOR.g);
	vec3 chips = mix(vec3(.058,.022,.008),vec3(.98,.61,.19),step(.54,COLOR.g));
	tone = mix(mix(steel,chips,dust),ash,haze);
	opacity = vec3((1.-smoothstep(.15,1.,a))*mix(.96,.081+.146*dust,haze),haze,COLOR.r);
}

void fragment() {
	vec2 corner = (UV-.5)*2.;
	float d = dot(corner,corner);
	float edge = mix(.31,.03,opacity.y);
	float mist = 1.-smoothstep(edge,1.,d);
	if (opacity.y>.5) {
		// Frayed wisps drift with the impact. The centre remains translucent.
		vec2 uv = UV*.53+vec2(opacity.z,opacity.z*1.27+.19*age);
		float ash = texture(flecks,uv).r;
		mist *= .53+.51*ash;
	}
	ALBEDO = tone;
	ALPHA = mist*mix(1.,mist*mist,opacity.y)*opacity.x;
}
