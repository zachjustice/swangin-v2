shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
#include "res://shaders/surface.gdshaderinc"

// One material per rig. The exposed coat follows the species in each outfit.
uniform vec3 neck;
uniform vec3 arms;
uniform vec3 paws;
// Dither passing rivals to retain opaque depth and the warmed skinning pipeline.
instance uniform float occlusion : hint_range(0.0, 1.0) = 0.0;
instance uniform float protection : hint_range(0.0, 1.0) = 0.0;
instance uniform float moon = 0.0;
instance uniform vec3 sun = vec3(.4176,.6157,-.6683);
instance uniform float marked = 0.0;
instance uniform float surge = 0.0;
varying float height;
varying flat float finish;

void vertex() {
	height = VERTEX.y;
	finish = floor(COLOR.a * 16.0);
}

void fragment() {
	vec3 pigment = clamp(COLOR.rgb,vec3(.003),vec3(1.));
	float edge = clamp(1. - dot(VIEW, NORMAL), .0, 1.);
	if (finish == 2. || finish == 3. || finish == 4. || finish == 14.) {
		if (finish == 2.) {
			pigment *= neck;
		} else if (finish == 4.) {
			pigment *= arms;
		} else if (finish == 14.) {
			pigment *= paws;
		}
		pigment *= 1.14;
	} else if (finish == 6.) {
		pigment = vec3(.94,.536,.128);
	} else if (finish == 7.) {
		pigment = mix(vec3(.021,.014,.014),vec3(.81,.73,.61),smoothstep(.29,.40,pigment.r));
	} else {
		pigment = pigment*1.56 + vec3(.019,.018,.009);
	}
	ALBEDO = clamp(pigment,vec3(.0),vec3(1.));
	float sunward = max(.0,dot(NORMAL,mat3(VIEW_MATRIX)*sun));
	float rim = smoothstep(.76,.91,edge) * sunward;
	EMISSION = pigment*(.22+.19*moon);
	EMISSION += mix(vec3(.21,.087,.015),vec3(.19,.34,.52),moon)*rim;
	EMISSION += vec3(.77,.32,.061)*marked*(.023+.65*edge*edge*edge);
	EMISSION += pigment*marked*vec3(.39,.186,.045);
	// Show immunity with a moving band and frosted edge. Reuse opaque depth and pipeline.
	if (protection > 0.001) {
		float band = abs(fract(clamp(height,-4.0,4.0) * 0.34 - TIME * 1.32) - 0.5);
		float sweep = 1.0 - smoothstep(0.016, 0.085, band);
		float frost = smoothstep(0.27, 0.94, edge);
		EMISSION += vec3(0.25, 0.66, 0.95) * protection *
			(0.48 * frost + sweep * (0.079 + 0.27 * frost));
	}
	if (finish == 8.0) {
		EMISSION += vec3(.61,.63,.60);
	}
	// Briefly ink the runner, keeping the shape legible against both sun and shade.
	if (surge > .0) {
		float brush = smoothstep(.41,.72,edge);
		float gold = smoothstep(.70,.91,edge);
		ALBEDO *= 1.-.82*surge;
		EMISSION *= 1.-.72*surge;
		EMISSION += surge*(vec3(.009,.025,.021)+brush*vec3(.45,.14,.026)+gold*vec3(.96,.86,.46));
	}
	// Finish indices come from blender/explorer_mesh.py. Use the skinned
	// UVs so the weave follows the pose. Keep eye glints smooth and legible.
	float layer = CLOTH_MAP;
	float relief = .68;
	float bias = finish == 9. ? -.28 : .0;
	if (finish == 6.) {
		layer = IRON_MAP;
		METALLIC = .87;
		bias = -.09;
	} else if (finish == 7. || finish == 8.) {
		layer = IRON_MAP;
		relief = .036;
		bias = -.21;
	} else if (finish == 5.) {
		layer = WEAR_MAP;
	} else if (finish == 2. || finish == 3. || finish == 4. || finish == 14.) {
		layer = WEAR_MAP;
		relief = .41;
		bias = .21;
	}
	surface_detail(layer,UV*3.2,VERTEX,relief,bias,NORMAL,ROUGHNESS);
	if (occlusion > 0.001) {
		float noise = fract(52.982 * fract(dot(FRAGCOORD.xy, vec2(0.06711, 0.00584))));
		if (noise < occlusion) {
			discard;
		}
	}
}
