shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled;

instance uniform int kind;
instance uniform float age;
instance uniform vec3 follow;
varying vec3 pigment;
varying float opacity;
varying float mist;

void vertex() {
	bool flash = kind==0;
	bool chip = kind==1;
	bool spark = kind==2 || kind==5;
	bool blood = kind==3;
	bool cut = kind==6;
	vec3 path = VERTEX;
	vec3 drive = vec3(0.);
	float radius = .012;
	float gravity = 9.7;
	float drag = 3.;
	float trail = .004;
	float life = .34;
	mist = 0.;
	opacity = 1.;
	pigment = vec3(.6);
	if (flash) {
		mist = step(.45,COLOR.a);
		float fire = 1.-mist;
		float vent = 1.-step(.16,COLOR.a);
		path.xy *= mix(.22,.47,mist)+vent*.4;
		path.z = -abs(path.z)*(.71-.56*vent)-.28;
		drive = path*(.44+.71*COLOR.g)*mix(7.4,2.46,mist);
		life = mix(.032+.016*COLOR.r,.17+.23*COLOR.r,mist);
		radius = mix(.021+.019*COLOR.b,.057+.172*age,mist)*(1.-.56*vent);
		pigment = mix(vec3(.39,.36,.32),vec3(4.7,1.43,.24)+COLOR.b*vec3(.8,.84,.39),fire);
		opacity = mix(.96,.177,mist);
		gravity = -1.58*mist;
		trail = fire*.006;
		drag = 6.;
		if (COLOR.a<.03) {
			drive = vec3(0.);
			radius = .052;
			life = .048;
			pigment = vec3(5.,3.1,.77);
		}
	} else if (cut) {
		float fiber = step(.63,COLOR.a);
		drive = path*vec3(6.15,4.72,.6)*(.57+.55*COLOR.g);
		drive.z += 1.4;
		life = .128+.104*COLOR.r;
		trail = .008+fiber*.006;
		pigment = mix(vec3(.21,.003,.004),vec3(.9,.054,.024),COLOR.b);
		radius = .013+.017*COLOR.g;
		opacity = .92;
		if (COLOR.a<.18) {
			mist = 1.;
			radius = .112+.43*age;
			pigment = vec3(.82,.46,.23);
			drive *= .51;
			opacity = .52;
			trail = .0;
		}
	} else if (blood) {
		float spray = step(.27,COLOR.a);
		drive = path*vec3(1.81,1.81,2.6)*(.59+.93*COLOR.g);
		drive.z -= .84;
		life = .091+.13*COLOR.r;
		pigment = mix(vec3(.076,.001,.002),vec3(.47,.019,.018),COLOR.b);
		radius = (.006+.013*COLOR.g)*(1.-.57*spray);
		opacity = .85-.24*spray;
		trail = .005+.009*COLOR.g;
	} else if (chip) {
		mist = step(.78,COLOR.a);
		drive = path*(1.5+6.23*COLOR.g);
		drive.z -= 1.;
		drive *= 1.-mist*.71;
		life = .14+.22*COLOR.r;
		pigment = mix(vec3(.159,.049,.007),vec3(.84,.5,.207),COLOR.b);
		radius = mix(.005+.01*COLOR.a,.069+age*.181,mist);
		trail = .006*(1.-mist);
		opacity = 1.-.84*mist;
		gravity = mix(9.7,1.7,mist);
	} else if (spark) {
		drive = path*(2.7+8.4*COLOR.g);
		life = .07+.151*COLOR.r;
		pigment = mix(vec3(1.73,.31,.019),vec3(5.47,3.49,.84),COLOR.b);
		radius = .005+.008*COLOR.a;
		trail = .008;
		if (kind==5) {
			drive.xy *= 1.27;
			drive.z *= .67;
			radius += .013;
			trail = .019;
			if (COLOR.a<.13) {
				drive *= .026;
				radius = .194;
				life = .099;
				gravity = 0.;
			}
		}
	} else {
		mist = step(.2,COLOR.a);
		drive = path*(.46+COLOR.g)*mix(2.36,.58,mist);
		life = .105+.23*COLOR.r;
		pigment = mix(vec3(2.6,.67,.113),vec3(.114,.089,.081),mist);
		radius = mix(.005,.047+.082*age,mist);
		gravity = mix(8.4,-2.8,mist);
		opacity = mix(.95,.13,mist);
	}
	float t = age + (flash ? .006 : .014);
	if (cut) {
		t = age+.005;
		opacity *= smoothstep(.0,.015,age);
	}
	float a = clamp(t/life,0.,1.);
	vec3 world = mat3(MODEL_MATRIX)*drive;
	vec3 offset = world*((1.-exp(-drag*t))/drag);
	offset.y -= gravity*t*t;
	if (flash && mist==0.) {
		offset += follow;
	}
	vec3 center = MODELVIEW_MATRIX[3].xyz + mat3(VIEW_MATRIX)*offset;
	vec2 velocity = (mat3(VIEW_MATRIX)*(world*exp(-drag*t)-vec3(.0,2.*gravity*t,.0))).xy;
	vec2 tangent = velocity + vec2(.0,.0001);
	tangent *= inversesqrt(max(1.e-10,dot(tangent,tangent)));
	vec2 side = vec2(-tangent.y,tangent.x);
	vec2 corners = UV*2.-1.;
	float streak = min(.131,length(velocity)*trail);
	float pixel = 2.*abs(center.z)/(abs(PROJECTION_MATRIX[1][1])*VIEWPORT_SIZE.y);
	float minimum = min(.032,pixel*((blood || cut) ? .91 : .72));
	float size = max(radius,minimum)*(1.-a*.59*(1.-mist));
	center.xy += (corners.x*side*size+corners.y*tangent*(size+streak))*(1.-step(1.,a));
	POSITION = PROJECTION_MATRIX*vec4(center,1.);
	opacity *= 1.-smoothstep(.24,1.,a);
	opacity *= step(0.,age);
}

void fragment() {
	vec2 q = UV*2.-1.;
	float r = dot(q,q);
	float grain = sin((q.x+q.y)*9.+COLOR.g*63.)*cos(q.y*14.+q.x*5.+age*7.);
	float shape = 1.-smoothstep(.13,1.,r);
	vec3 tint = pigment;
	if (mist>.5) {
		float cloud = .69+.21*grain+.1*cos(q.x*21.+grain*3.);
		shape = pow(max(.0,1.-r),1.76)*cloud;
	} else if (kind==0) {
		float heat = 1.-smoothstep(.0,.83,r+.18*grain);
		float outer = 1.-smoothstep(.08,1.,r+.114*grain);
		shape = .83*heat+.17*outer;
		tint = mix(vec3(2.1,.35,.024),pigment,heat);
	} else if (kind==1) {
		float x = q.x+.073*grain;
		float edge = max(abs(x)+.41*abs(q.y-.17),abs(q.y+.29*x));
		shape = 1.-smoothstep(.68,.83,edge);
		tint *= .79+.28*sign(x)+.11*grain;
	} else if (kind==5 && COLOR.a<.13) {
		float hot = 1.-smoothstep(.0,.26,r);
		float glint = 1.-smoothstep(.01,.18,abs(q.x*q.y)*5.);
		shape = max(.62*shape,hot+glint*(1.-smoothstep(.1,1.,r)));
		tint = mix(vec3(2.4,.42,.034),vec3(5.3,3.7,1.2),hot);
	} else if (kind==2 || kind==5) {
		float edge = abs(q.x)+.28*abs(q.y-.36);
		shape = (1.-smoothstep(.14,.74,edge))*(1.-smoothstep(.39,1.,abs(q.y)));
		tint *= mix(vec3(.8,.2,.02),vec3(1.),smoothstep(-1.,.66,q.y));
	} else if (kind==6 && COLOR.a>.63) {
		float fiber = abs(q.x+.12*grain)+.54*abs(q.y+.045);
		shape = (1.-smoothstep(.36,.76,fiber))*(1.-smoothstep(.46,1.,abs(q.y)));
		tint = mix(vec3(.54,.22,.05),vec3(1.64,1.03,.6),smoothstep(-.74,.34,q.y));
	} else if (kind==3 || kind==6) {
		float edge = length(q*vec2(1.21-q.y*.27,1.))+.162*grain;
		shape = 1.-smoothstep(.3,.93,edge);
		tint *= .85+.26*q.y+.19*grain;
	}
	ALBEDO = tint;
	ALPHA = shape*opacity;
}
