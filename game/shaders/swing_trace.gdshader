shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, fog_disabled, shadows_disabled;

uniform vec3 path[61]; // SwingPath.MAX_STEPS plus the chest.
uniform float marks[32]; // SwingTrace.MARK_SLOTS, zero for spare quads.
uniform int segments;
uniform float fade_steps = 1.;
uniform bool contact;
uniform bool blocked;
uniform bool returning;

varying flat float marker;
varying vec2 offset;
varying float progress;
varying float clearance;
varying float tip_gap;

// Differentiate the perspective divide for steep dives and end-on views.
vec2 projected(vec3 p, vec3 tangent, mat3 view) {
	vec3 v = view*tangent;
	return v.xy*(-p.z)+p.xy*v.z;
}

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
	if (marker==1.) {
		float radius = contact ? (blocked ? .046 : .034) : .0;
		vec2 corner = offset;
		if (returning) {
			vec3 leg = path[segments]-path[max(segments-4,0)];
			vec2 dir = projected(p,leg,mat3(VIEW_MATRIX));
			vec2 along = dir*inversesqrt(max(.00000001,dot(dir,dir)));
			// Align the incoming stem with the ribbon, with the bend at the tip.
			corner = vec2(along.y,-along.x)*(offset.x+.36)+along*(offset.y-.54);
			radius = .052*smoothstep(.4,1.1,distance(path[0],path[segments]));
		}
		p.xy += corner*radius*max(.0,-p.z)/scale;
	} else {
		// Join quadratic spans at their midpoints. Clamp spare vertices
		// onto the final sample, keeping both ends at the exact forecast.
		float step_index = marker>1. ? marks[int(marker)-2] : VERTEX.x;
		int k = min(int(step_index),segments);
		float t = min(1.,step_index-float(k));
		vec3 a = path[max(k-1,0)];
		vec3 b = path[k];
		vec3 c = path[min(k+1,segments)];
		vec3 left = mix(a,b,t);
		vec3 right = mix(b,c,t);
		vec3 center = (b+mix(left,right,t))*.5;
		vec3 tangent = (k==0 || k==segments) ? c-a : right-left;
		p = (VIEW_MATRIX*vec4(center,1.)).xyz;
		vec2 dir = projected(p,tangent,mat3(VIEW_MATRIX));
		vec2 along = dir*inversesqrt(max(.00000001,dot(dir,dir)));
		vec2 normal = vec2(-along.y,along.x);
		progress = clamp((step_index-.5)/fade_steps,.0,1.);
		// In a dive, start under the boots. Leave room to read even a
		// one-metre glide at minimum look-ahead and braking speed.
		vec3 delta = center-path[0];
		float reach = length(delta);
		float dive = smoothstep(.6,.96,-delta.y/max(.001,reach));
		float room = clamp(distance(path[0],path[segments])*.52,.32,.99);
		clearance = reach-mix(.32,room,dive);
		if ((returning || contact) && end.z<-.01) {
			tip_gap = length(p.xy/max(.01,-p.z)-end.xy/(-end.z))*scale;
		}
		float near_eye = 1.-smoothstep(4.,25.,-p.z);
		if (marker>1.) {
			// Fade chevrons where foreshortening stacks several together.
			float spread = length(dir)*scale/max(.001,p.z*p.z*length(tangent));
			vec2 pixels = p.xy*scale*VIEWPORT_SIZE.y*.5/max(.01,-p.z);
			float aim = distance(pixels,vec2(.0,clamp(pixels.y,-26.,.0)));
			clearance = smoothstep(.006,.017,spread)*smoothstep(14.,26.,aim);
			clearance *= returning ? smoothstep(.09,.13,tip_gap) : smoothstep(.06,.09,tip_gap);
			float radius = step_index>0. ? .021+.014*near_eye : .0;
			p.xy += (normal*offset.x+along*offset.y)*radius*max(.0,-p.z)/scale;
		} else {
			// Reserve three pixels of ink per side at small render sizes.
			// Thinner outlines blend into bright clouds under temporal AA.
			float width = max(.0058+.0045*near_eye,10.2/VIEWPORT_SIZE.y)+(blocked ? .001 : .0);
			p.xy += normal*offset.y*width*max(.0,-p.z)/scale;
		}
	}
	POSITION = PROJECTION_MATRIX*vec4(p,1.);
}

void fragment() {
	vec3 mint = mix(vec3(.28,1.85,1.14),vec3(.06,1.65,.91),progress);
	vec3 tint = blocked ? vec3(1.,.036,.052) : mint;
	vec3 ink = vec3(.009,.039,.036);
	if (marker>.5) {
		vec2 q = abs(offset);
		float stroke = blocked ? max(abs(q.x-q.y)*.707,length(q)-.58) : abs(length(q)-.57);
		float width = .115;
		if (marker>1.) {
			stroke = max(abs(offset.y-.37+q.x)*.707,length(offset)-.68);
			width = .16;
		} else if (returning) {
			// A hairpin pointing back down the incoming leg.
			vec2 u = vec2(offset.x,offset.y-.18);
			float bend = abs(length(vec2(u.x,max(u.y,.0)))-.36);
			float stem = max(bend,-offset.y-.52);
			vec2 head = vec2(abs(offset.x-.36),offset.y+.57);
			stroke = min(stem,max(abs(head.x-head.y)*.707,length(head)-.45));
			tint = vec3(.43,1.,.77);
		}
		float aa = max(.04,fwidth(stroke)*.55);
		ALBEDO = mix(tint,ink,smoothstep(width-aa,width+aa,stroke));
		ALPHA = clearance*(1.-smoothstep(width+.10-aa,width+.10+aa,stroke));
	} else {
		float d = abs(offset.y);
		float aa = fwidth(offset.y)*.35;
		ALBEDO = mix(tint,ink,smoothstep(.35-aa,.35+aa,d));
		float fade = (blocked ? .12 : .21)*smoothstep(.36,1.,progress);
		float opacity = smoothstep(.0,.34,clearance);
		if (returning) {
			opacity *= smoothstep(.037,.050,tip_gap);
		} else if (!blocked) {
			opacity *= smoothstep(.014,.024,tip_gap);
		}
		ALPHA = (1.-smoothstep(.92-aa,.92+aa,d))*opacity*(1.-fade);
	}
}
