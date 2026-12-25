shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, fog_disabled, shadows_disabled;

uniform vec3 path[61]; // SwingPath.MAX_STEPS plus the chest.
uniform int segments;
uniform float fade_steps = 1.;
uniform bool contact;
uniform bool blocked;

varying flat float marker;
varying vec2 offset;
varying float progress;
varying float clearance;
varying float tip_gap;

void vertex() {
	marker = VERTEX.z;
	offset = VERTEX.xy;
	// The renderer can flip the projection's Y axis. Widths stay positive.
	float scale = abs(PROJECTION_MATRIX[1][1]);
	vec3 end = (VIEW_MATRIX*vec4(path[segments],1.)).xyz;
	vec3 p = end;
	progress = .0;
	clearance = 1.;
	tip_gap = 1.;
	if (marker>.5) {
		float radius = contact ? (blocked ? .046 : .034) : .0;
		p.xy += offset*radius*max(.0,-p.z)/scale;
	} else {
		// Join quadratic spans at their midpoints. Clamp spare vertices
		// onto the final sample, keeping both ends at the exact forecast.
		int k = min(int(VERTEX.x),segments);
		float t = min(1.,VERTEX.x-float(k));
		vec3 a = path[max(k-1,0)];
		vec3 b = path[k];
		vec3 c = path[min(k+1,segments)];
		vec3 left = mix(a,b,t);
		vec3 right = mix(b,c,t);
		vec3 center = (b+mix(left,right,t))*.5;
		vec3 tangent = (k==0 || k==segments) ? c-a : right-left;
		p = (VIEW_MATRIX*vec4(center,1.)).xyz;
		vec3 v = mat3(VIEW_MATRIX)*tangent;
		// Differentiate the perspective divide so the edges stay parallel
		// even on steep dives and when the camera looks down the curve.
		vec2 dir = v.xy*(-p.z)+p.xy*v.z;
		vec2 normal = vec2(-dir.y,dir.x)*inversesqrt(max(.00000001,dot(dir,dir)));
		progress = clamp((VERTEX.x-.5)/fade_steps,.0,1.);
		// In a dive, start under the boots. Leave room to read even a
		// one-metre glide at minimum look-ahead and braking speed.
		vec3 delta = center-path[0];
		float reach = length(delta);
		float dive = smoothstep(.6,.96,-delta.y/max(.001,reach));
		float room = clamp(distance(path[0],path[segments])*.52,.32,.99);
		clearance = reach-mix(.32,room,dive);
		if (contact && !blocked && end.z<-.01) {
			// Leave the centre of the landing ring open.
			tip_gap = length(p.xy/max(.01,-p.z)-end.xy/(-end.z))*scale;
		}
		float width = .0088-.0024*progress+(blocked ? .001 : .0);
		p.xy += normal*offset.y*width*max(.0,-p.z)/scale;
	}
	POSITION = PROJECTION_MATRIX*vec4(p,1.);
}

void fragment() {
	vec3 mint = mix(vec3(.66,1.,.84),vec3(.19,.98,.67),progress);
	vec3 tint = blocked ? vec3(1.,.036,.052) : mint;
	vec3 ink = vec3(.009,.039,.036);
	if (marker>.5) {
		vec2 q = abs(offset);
		float stroke = blocked ? max(abs(q.x-q.y)*.707,length(q)-.58) : abs(length(q)-.57);
		float aa = max(.04,fwidth(stroke)*.55);
		ALBEDO = mix(tint,ink,smoothstep(.115-aa,.115+aa,stroke));
		ALPHA = 1.-smoothstep(.215-aa,.215+aa,stroke);
	} else {
		float d = abs(offset.y);
		float aa = fwidth(offset.y)*.5;
		ALBEDO = mix(tint,ink,smoothstep(.54-aa,.54+aa,d));
		float fade = (blocked ? .12 : .21)*smoothstep(.36,1.,progress);
		float opacity = smoothstep(.0,.34,clearance)*smoothstep(.014,.024,tip_gap);
		ALPHA = (1.-smoothstep(.88-aa,.88+aa,d))*opacity*(1.-fade);
	}
}
