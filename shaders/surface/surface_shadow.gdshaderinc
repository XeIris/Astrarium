// Shared Catmull-Rom / bilinear terrain height lookups and cast-shadow raymarch for
// shaders/surface/shadow_map.glsl, shaders/surface/ground.gdshader, and shaders/surface/rock.gdshader.
// Constants match sim/surface/surface_shadow.gd (checked by tools/rulecheck.py TWINS).

const int SURF_SHADOW_STEPS = 40;
const float SURF_SHADOW_FIRST = 0.6;
const float SURF_SHADOW_GROWTH = 1.32;
const float SURF_SHADOW_BIAS = 0.05;
const float SURF_SHADOW_BIAS_K = 0.002;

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

// Height-only Catmull-Rom lookup with 1-cell patch cache: consecutive geometric shadow
// march steps stay in the same cell, reusing its 4x4 texels with zero extra fetches.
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

// Smooth bilinear lookup (no diagonal triangle split) via one textureGather.
float bilinear_grid_y(sampler2D tex, float half_m, float n_m1, float inv_n, float inv_step, float inv_2R, vec2 en) {
	vec2 f = clamp((en + half_m) * inv_step, vec2(0.0), vec2(n_m1 - 1e-4));
	ivec2 c = min(ivec2(floor(f)), ivec2(int(n_m1) - 1));
	vec2 t = f - vec2(c);
	vec4 q = textureGather(tex, vec2(c + ivec2(1, 1)) * inv_n, 0);
	float y = mix(mix(q.w, q.z, t.x), mix(q.x, q.y, t.x), t.y);
	return y - dot(en, en) * inv_2R;
}

// Smooth Catmull-Rom height across the near/far seam. Clamps safely at |en| == far_half so
// border texels of the far shadow map evaluate true ground height; march loops stop at far_half.
float surf_smooth_height(sampler2D near_h, sampler2D far_h, vec2 en, float near_half, float far_half,
		float near_m1, float inv_near_n, float inv_near_step,
		float far_m1, float inv_far_n, float inv_far_step, float inv_2R,
		inout int cache_grid, inout ivec2 cache_c, inout mat4 cache_m) {
	float edge = max(abs(en.x), abs(en.y));
	if (edge < near_half * 0.9)
		return bicubic_grid_y_cached(near_h, 0, near_half, near_m1, inv_near_n, inv_near_step, inv_2R, en, cache_grid, cache_c, cache_m);
	if (edge < near_half) {
		float u = smoothstep(0.9, 1.0, edge / near_half);
		float hn = bicubic_grid_y_cached(near_h, 0, near_half, near_m1, inv_near_n, inv_near_step, inv_2R, en, cache_grid, cache_c, cache_m);
		int fg = -1; ivec2 fc = ivec2(-999); mat4 fm = mat4(0.0);
		float hf = bicubic_grid_y_cached(far_h, 1, far_half, far_m1, inv_far_n, inv_far_step, inv_2R, en, fg, fc, fm);
		return mix(hn, hf, u);
	}
	return bicubic_grid_y_cached(far_h, 1, far_half, far_m1, inv_far_n, inv_far_step, inv_2R, en, cache_grid, cache_c, cache_m);
}

// SurfaceShadow.visibility, step for step: C1-smooth Catmull-Rom march (0.6 m to ~40 km).
float surf_sun_visibility(sampler2D near_h, sampler2D far_h, vec2 en, float here_y, vec3 sun, float sun_ang,
		float near_half, float far_half, float top,
		float near_m1, float inv_near_n, float inv_near_step,
		float far_m1, float inv_far_n, float inv_far_step, float inv_2R,
		inout int cache_grid, inout ivec2 cache_c, inout mat4 cache_m) {
	if (sun.y <= -sun_ang) return 0.0;
	vec2 horiz = vec2(-sun.x, sun.z);
	float inv_2sun = 1.0 / (2.0 * sun_ang);
	float vis = 1.0;
	float t = SURF_SHADOW_FIRST;
	for (int k = 0; k < SURF_SHADOW_STEPS; k++) {
		vec2 q = en + horiz * t;
		float ray = here_y + sun.y * t;
		if (ray > top) break;
		if (max(abs(q.x), abs(q.y)) >= far_half) break;
		float ground = surf_smooth_height(near_h, far_h, q, near_half, far_half,
			near_m1, inv_near_n, inv_near_step, far_m1, inv_far_n, inv_far_step, inv_2R,
			cache_grid, cache_c, cache_m);
		float rise = (ground + SURF_SHADOW_BIAS + SURF_SHADOW_BIAS_K * t - ray) / t;
		vis = min(vis, clamp(0.5 - rise * inv_2sun, 0.0, 1.0));
		if (vis <= 0.0) return 0.0;
		t *= SURF_SHADOW_GROWTH;
	}
	return smoothstep(0.0, 1.0, vis);
}

float sample_vis_grid(sampler2D tex, float half_m, vec2 en) {
	float inv_n = 1.0 / float(textureSize(tex, 0).x);
	vec2 uv = clamp(en / (2.0 * half_m) + 0.5, vec2(0.0), vec2(1.0));
	return textureLod(tex, uv * (1.0 - inv_n) + 0.5 * inv_n, 0.0).r;
}

float surf_sample_shadow_map(sampler2D near_vis, sampler2D far_vis, float near_half, float far_half,
		float sun_ang, vec2 en, vec3 sun) {
	if (sun.y <= -sun_ang) return 0.0;
	float edge = max(abs(en.x), abs(en.y));
	if (edge >= far_half) return 1.0;
	if (edge < near_half * 0.9) return sample_vis_grid(near_vis, near_half, en);
	if (edge < near_half) {
		float u = smoothstep(0.9, 1.0, edge / near_half);
		return mix(sample_vis_grid(near_vis, near_half, en), sample_vis_grid(far_vis, far_half, en), u);
	}
	return sample_vis_grid(far_vis, far_half, en);
}
