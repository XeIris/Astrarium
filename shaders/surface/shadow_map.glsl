#[compute]
#version 450
// Cached terrain cast-shadow visibility map (SurfaceShadowGPU): evaluates ground.gdshader's
// exact 40-step Catmull-Rom sun_visibility() over the near or far grid once per Sun change so
// ground.gdshader and rock.gdshader replace per-pixel/per-vertex marches with one bilinear fetch.

layout(local_size_x = 8, local_size_y = 8, local_size_z = 1) in;

layout(set = 0, binding = 0) uniform sampler2D uNearH;
layout(set = 0, binding = 1) uniform sampler2D uFarH;
layout(r8, set = 0, binding = 2) uniform restrict writeonly image2D outVis;

layout(push_constant, std430) uniform Params {
	vec4 sun_ang;     // xyz = normalized sun dir (site frame: x west, y up, z north), w = sun_ang
	vec4 geom;        // x = near_half, y = far_half, z = radius, w = top
	vec4 target;      // x = target_half, y = out_n, z = 0, w = 0
} P;

vec4 cr_w(float t) {
	float t2 = t * t;
	float t3 = t2 * t;
	return 0.5 * vec4(
		-t + 2.0 * t2 - t3,
		2.0 - 5.0 * t2 + 3.0 * t3,
		t + 4.0 * t2 - 3.0 * t3,
		-t2 + t3
	);
}

float bicubic_grid_y_cached(sampler2D tex, int grid_id, float half_m, float n_m1, float inv_n, float inv_step, float inv_2R,
		vec2 en, inout int cache_grid, inout ivec2 cache_c, inout mat4 cache_m) {
	vec2 f = clamp((en + half_m) * inv_step, vec2(0.0), vec2(n_m1 - 1e-4));
	ivec2 c = ivec2(floor(f));
	vec2 t = f - vec2(c);
	if (cache_grid != grid_id || cache_c != c) {
		vec4 q00 = textureGather(tex, vec2(c) * inv_n, 0);
		vec4 q10 = textureGather(tex, vec2(c + ivec2(2, 0)) * inv_n, 0);
		vec4 q01 = textureGather(tex, vec2(c + ivec2(0, 2)) * inv_n, 0);
		vec4 q11 = textureGather(tex, vec2(c + ivec2(2, 2)) * inv_n, 0);
		cache_m = mat4(
			vec4(q00.w, q00.z, q10.w, q10.z),
			vec4(q00.x, q00.y, q10.x, q10.y),
			vec4(q01.w, q01.z, q11.w, q11.z),
			vec4(q01.x, q01.y, q11.x, q11.y)
		);
		cache_grid = grid_id;
		cache_c = c;
	}
	vec4 wx = cr_w(t.x);
	vec4 wy = cr_w(t.y);
	vec4 rx = vec4(dot(cache_m[0], wx), dot(cache_m[1], wx), dot(cache_m[2], wx), dot(cache_m[3], wx));
	return dot(rx, wy) - dot(en, en) * inv_2R;
}

float smooth_height(vec2 en, float near_half, float far_half,
		float near_m1, float inv_near_n, float inv_near_step,
		float far_m1, float inv_far_n, float inv_far_step, float inv_2R,
		inout int cache_grid, inout ivec2 cache_c, inout mat4 cache_m) {
	float edge = max(abs(en.x), abs(en.y));
	if (edge >= far_half) return -1e9;
	if (edge < near_half * 0.9)
		return bicubic_grid_y_cached(uNearH, 0, near_half, near_m1, inv_near_n, inv_near_step, inv_2R, en, cache_grid, cache_c, cache_m);
	if (edge < near_half) {
		float u = smoothstep(0.9, 1.0, edge / near_half);
		float hn = bicubic_grid_y_cached(uNearH, 0, near_half, near_m1, inv_near_n, inv_near_step, inv_2R, en, cache_grid, cache_c, cache_m);
		int fg = -1; ivec2 fc = ivec2(-999); mat4 fm = mat4(0.0);
		float hf = bicubic_grid_y_cached(uFarH, 1, far_half, far_m1, inv_far_n, inv_far_step, inv_2R, en, fg, fc, fm);
		return mix(hn, hf, u);
	}
	return bicubic_grid_y_cached(uFarH, 1, far_half, far_m1, inv_far_n, inv_far_step, inv_2R, en, cache_grid, cache_c, cache_m);
}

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
	float here_y = smooth_height(en, near_half, far_half, near_m1, inv_near_n, inv_near_step,
		far_m1, inv_far_n, inv_far_step, inv_2R, cache_grid, cache_c, cache_m);

	vec2 horiz = vec2(-sun.x, sun.z);
	float inv_2sun = 1.0 / (2.0 * sun_ang);
	float vis = 1.0;
	float t = 0.6;
	for (int k = 0; k < 40; k++) {
		vec2 q = en + horiz * t;
		float ray = here_y + sun.y * t;
		if (ray > top) break;
		if (max(abs(q.x), abs(q.y)) >= far_half) break;
		float ground = smooth_height(q, near_half, far_half, near_m1, inv_near_n, inv_near_step,
			far_m1, inv_far_n, inv_far_step, inv_2R, cache_grid, cache_c, cache_m);
		float rise = (ground + 0.05 + 0.002 * t - ray) / t;
		vis = min(vis, clamp(0.5 - rise * inv_2sun, 0.0, 1.0));
		if (vis <= 0.0) {
			imageStore(outVis, px, vec4(0.0));
			return;
		}
		t *= 1.32;
	}
	imageStore(outVis, px, vec4(smoothstep(0.0, 1.0, vis), 0.0, 0.0, 1.0));
}
