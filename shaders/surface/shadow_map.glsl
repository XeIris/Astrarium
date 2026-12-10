#[compute]
#version 450
// Cached terrain cast-shadow visibility map (SurfaceShadowGPU): evaluates SurfaceShadow's
// 40-step Catmull-Rom march over the near or far grid once per Sun change so ground.gdshader
// and rock.gdshader sample one bilinear texel instead of marching per pixel/vertex.

layout(local_size_x = 8, local_size_y = 8, local_size_z = 1) in;

layout(set = 0, binding = 0) uniform sampler2D uNearH;
layout(set = 0, binding = 1) uniform sampler2D uFarH;
layout(r8, set = 0, binding = 2) uniform restrict writeonly image2D outVis;

layout(push_constant, std430) uniform Params {
	vec4 sun_ang;     // xyz = normalized sun dir (site frame: x west, y up, z north), w = sun_ang
	vec4 geom;        // x = near_half, y = far_half, z = radius, w = top
	vec4 target;      // x = target_half, y = out_n, z = 0, w = 0
} P;

#include "res://shaders/surface/surface_shadow.gdshaderinc"

void main() {
	ivec2 px = ivec2(gl_GlobalInvocationID.xy);
	int out_n = int(P.target.y + 0.5);
	if (px.x >= out_n || px.y >= out_n) return;

	vec3 sun = P.sun_ang.xyz;
	float sun_ang = P.sun_ang.w;
	if (sun.y <= -sun_ang) {
		imageStore(outVis, px, vec4(0.0));
		return;
	}

	float near_half = P.geom.x;
	float far_half = P.geom.y;
	float inv_2R = 1.0 / (2.0 * P.geom.z);
	float top = P.geom.w;

	int near_n = textureSize(uNearH, 0).x;
	int far_n = textureSize(uFarH, 0).x;
	float near_m1 = float(near_n - 1);
	float far_m1 = float(far_n - 1);
	float inv_near_n = 1.0 / float(near_n);
	float inv_far_n = 1.0 / float(far_n);
	float inv_near_step = near_m1 / (2.0 * near_half);
	float inv_far_step = far_m1 / (2.0 * far_half);

	vec2 en = (vec2(px) / float(out_n - 1) * 2.0 - 1.0) * P.target.x;
	int cache_grid = -1;
	ivec2 cache_c = ivec2(-999);
	mat4 cache_m = mat4(0.0);
	float here_y = surf_smooth_height(uNearH, uFarH, en, near_half, far_half,
		near_m1, inv_near_n, inv_near_step, far_m1, inv_far_n, inv_far_step, inv_2R,
		cache_grid, cache_c, cache_m);
	float vis = surf_sun_visibility(uNearH, uFarH, en, here_y, sun, sun_ang,
		near_half, far_half, top, near_m1, inv_near_n, inv_near_step,
		far_m1, inv_far_n, inv_far_step, inv_2R, cache_grid, cache_c, cache_m);
	imageStore(outVis, px, vec4(vis, 0.0, 0.0, 1.0));
}
