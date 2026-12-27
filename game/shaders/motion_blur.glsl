#[compute]
#version 450

layout(local_size_x = 8, local_size_y = 8) in;
layout(rgba16f, set = 0, binding = 0) uniform restrict image2D scene;
layout(rgba16f, set = 0, binding = 1) uniform restrict image2D result;
layout(set = 0, binding = 2) uniform sampler2D depth;
layout(set = 0, binding = 3) uniform sampler2D velocity;
layout(push_constant, std430) uniform Params {
	ivec2 size;
	int write_back;
	int padding;
} params;

void main() {
	ivec2 pixel = ivec2(gl_GlobalInvocationID.xy);
	if (any(greaterThanEqual(pixel, params.size))) return;

	// Godot supplies previous minus current UV, excluding TAA jitter.
	vec2 delta = texelFetch(velocity, pixel, 0).xy;
	vec2 motion = delta * vec2(params.size);
	float speed2 = dot(motion, motion);
	if (!(speed2 > 16.0 && dot(delta, delta) < 0.0625)) return;

	// Read an unchanged scene across workgroups. Only moving pixels touch
	// the temporary image, with exactly the same mask on both passes.
	if (params.write_back != 0) {
		imageStore(scene, pixel, imageLoad(result, pixel));
		return;
	}

	float speed = sqrt(speed2);
	vec2 direction = motion / speed;
	// Limit the shutter in render pixels so small faces retain their detail.
	float max_radius = clamp(float(params.size.y) / 480.0, 1.0, 2.0);
	float radius = min(0.13 * speed, max_radius);
	float z = texelFetch(depth, pixel, 0).r;
	vec4 center = imageLoad(scene, pixel);
	vec3 sum = center.rgb * 2.0;
	float weight = 2.0;
	for (int i = 1; i <= 2; ++i) {
		float tap = clamp(radius + 0.5 - float(i), 0.0, 1.0);
		if (tap <= 0.0) break;
		ivec2 step_px = ivec2(round(direction * float(i)));
		for (int side = -1; side <= 1; side += 2) {
			ivec2 q = clamp(pixel + side * step_px, ivec2(0), params.size - 1);
			// Reverse-Z is approximately reciprocal distance. Reject taps
			// across silhouettes before sampling their color.
			float dz = abs(texelFetch(depth, q, 0).r - z);
			if (dz > max(0.05 * z, 1e-6)) continue;
			sum += tap * imageLoad(scene, q).rgb;
			weight += tap;
		}
	}
	imageStore(result, pixel, vec4(sum / weight, center.a));
}
