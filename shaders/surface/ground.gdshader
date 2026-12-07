// THE GROUND AT A SITE, close up: the surveyed grids' mesh (SiteScene.terrain_mesh), its material chosen by
// height, slope and noise from the site's palette. The macro heightfield and its gradient are Catmull-Rom
// bicubic over the surveyed grids so hills, crater rims and cast shadows are C1-smooth with zero polygonal
// triangle snapping as the Sun moves. Sub-grid relief follows the world's own Hurst roughness ν(ℓ), layered
// with wind ripples (under air), micro-craters (airless), embedded gravel, bedrock strata and micro-AO.
// SurfaceShadow is the shadow march on the CPU. docs/physics/surface.md#the-ground-close-up.
shader_type spatial;
render_mode specular_disabled;

uniform vec3 uRockA;
uniform vec3 uRockB;
uniform vec3 uSoil;
uniform vec3 uGreen;
uniform float uGreenTop = -1.0;   // m: vegetation thins out to none here
uniform vec3 uHaze;
uniform vec3 uSunDir = vec3(0.0, 1.0, 0.0);   // site frame: x west, y up, z north
uniform float uDensity = 2.6e-5;
uniform float uScaleH = 8500.0;
uniform float uEye = 1.0;
// The eye's height over the ground under it, m.
uniform float uOver = 0.0;
uniform float uHasAir = 1.0;
uniform float uSkyI = 0.35;       // the flight ground's skylight
uniform vec3 uFillTint = vec3(1.0);
uniform float uSnowLine = 1.0e9;  // m: a world's frost line, in its own lapse rate
uniform float uRivers = 0.0;      // 1: UV2.y is log₁₀ drainage area, and water runs where it is large
// The grids' heights (SurfaceRelief), one texel a vertex, and the drop's radius.
uniform sampler2D uNearH : filter_nearest, repeat_disable;
uniform sampler2D uFarH : filter_nearest, repeat_disable;
// Cached cast-shadow visibility maps (SurfaceShadowGPU) when uShadowMap > 0.5.
uniform sampler2D uNearVis : filter_linear, repeat_disable;
uniform sampler2D uFarVis : filter_linear, repeat_disable;
uniform float uShadowMap = 0.0;
uniform float uNearHalf = 3200.0;
uniform float uFarHalf = 60000.0;
uniform float uRadius = 6.371e6;
uniform float uTop = 1.0e4;       // m: over the highest of the grids a ray is clear
uniform float uSunAng = 0.00465;  // the Sun's angular radius, rad
// The world's roughness: ν at the measured cell's scale, that scale, m, and the Hurst exponent.
uniform float uRoughCell = 40.0;
uniform float uCellM = 2000.0;
uniform float uHurst = 0.8;
// 1: an airless regolith, Lommel–Seeliger with an opposition surge; 0: Oren–Nayar under air.
uniform float uAirless = 0.0;
// The planet's patch beyond the far grid wears this colour (SurfaceSite.patch_colour): the grid's rim fades to it.
uniform vec3 uPatchCol = vec3(0.3);
// A stated dune field (SurfaceRelief): height, width, spacing, m; across-crest direction (east, north); the band's
// fade by the site's latitude, 0–1.
uniform vec4 uDunes = vec4(0.0);
uniform vec2 uDuneAcross = vec2(0.0, 1.0);
// The site's fresh craters on an airless world (SurfaceSite._set_crater_uniforms): east, north, radius, m, and a seed.
uniform vec4 uCraters[12];
uniform int uCraterN = 0;

varying vec3 vPlace;     // east, height, north in the site's frame
varying vec3 vNormalL;
varying float vChannel;
varying float vSunVis;
varying vec3 vSunView;
varying vec3 vMacroView;
varying float vMicroAO;
varying float vGlintMask;

// PCG2D (Jarzynski & Olano 2020): an integer hash, so the pattern does not swim with GPU sin().
uvec2 pcg2d(uvec2 v) {
	v = v * 1664525u + 1013904223u;
	v.x += v.y * 1664525u; v.y += v.x * 1664525u;
	v = v ^ (v >> 16u);
	v.x += v.y * 1664525u; v.y += v.x * 1664525u;
	v = v ^ (v >> 16u);
	return v;
}
float hash2(ivec2 c, uint s) { return float(pcg2d(uvec2(c) + uvec2(s, s * 747796405u)).x) * (1.0 / 4294967295.0); }
vec2 hash2v(ivec2 c, uint s) {
	uvec2 h = pcg2d(uvec2(c) + uvec2(s, s * 747796405u));
	return vec2(h) * (1.0 / 4294967295.0);
}

// 32 equally spaced unit-circle gradients (11.25° spacing, 4× denser than classic Perlin):
// avoids 8 SFU cos/sin calls per gnoise octave while keeping identical C2 isotropy and RMS.
const vec2 GRAD32[32] = vec2[32](
	vec2( 1.0000000,  0.0000000), vec2( 0.9807853,  0.1950903), vec2( 0.9238795,  0.3826834), vec2( 0.8314696,  0.5555702),
	vec2( 0.7071068,  0.7071068), vec2( 0.5555702,  0.8314696), vec2( 0.3826834,  0.9238795), vec2( 0.1950903,  0.9807853),
	vec2( 0.0000000,  1.0000000), vec2(-0.1950903,  0.9807853), vec2(-0.3826834,  0.9238795), vec2(-0.5555702,  0.8314696),
	vec2(-0.7071068,  0.7071068), vec2(-0.8314696,  0.5555702), vec2(-0.9238795,  0.3826834), vec2(-0.9807853,  0.1950903),
	vec2(-1.0000000,  0.0000000), vec2(-0.9807853, -0.1950903), vec2(-0.9238795, -0.3826834), vec2(-0.8314696, -0.5555702),
	vec2(-0.7071068, -0.7071068), vec2(-0.5555702, -0.8314696), vec2(-0.3826834, -0.9238795), vec2(-0.1950903, -0.9807853),
	vec2( 0.0000000, -1.0000000), vec2( 0.1950903, -0.9807853), vec2( 0.3826834, -0.9238795), vec2( 0.5555702, -0.8314696),
	vec2( 0.7071068, -0.7071068), vec2( 0.8314696, -0.5555702), vec2( 0.9238795, -0.3826834), vec2( 0.9807853, -0.1950903)
);
vec2 grad2(ivec2 c, uint s) {
	return GRAD32[pcg2d(uvec2(c) + uvec2(s, s * 747796405u)).x >> 27u];
}

// Quintic Perlin gradient noise in [-1, 1] with exact analytic gradient (value, d/dx, d/dy):
// avoids the rounded pillow artifacts of value noise.
vec3 gnoise_d(vec2 p, uint s) {
	vec2 i = floor(p);
	vec2 f = p - i;
	vec2 u = f * f * f * (f * (f * 6.0 - 15.0) + 10.0);
	vec2 du = 30.0 * f * f * (f * (f - 2.0) + 1.0);
	ivec2 c = ivec2(i);
	vec2 g00 = grad2(c, s);
	vec2 g10 = grad2(c + ivec2(1, 0), s);
	vec2 g01 = grad2(c + ivec2(0, 1), s);
	vec2 g11 = grad2(c + ivec2(1, 1), s);
	float v00 = dot(g00, f);
	float v10 = dot(g10, f - vec2(1.0, 0.0));
	float v01 = dot(g01, f - vec2(0.0, 1.0));
	float v11 = dot(g11, f - vec2(1.0, 1.0));
	float k1 = v10 - v00;
	float k2 = v01 - v00;
	float k4 = v00 - v10 - v01 + v11;
	float val = v00 + k1 * u.x + k2 * u.y + k4 * u.x * u.y;
	vec2 dg = g00 + (g10 - g00) * u.x + (g01 - g00) * u.y + (g00 - g10 - g01 + g11) * (u.x * u.y)
		+ du * vec2(k1 + k4 * u.y, k2 + k4 * u.x);
	return 1.414 * vec3(val, dg);
}

// Value-only quintic Perlin gradient noise (skips analytic derivative math for colour/mask fBm).
float gnoise(vec2 p, uint s) {
	vec2 i = floor(p);
	vec2 f = p - i;
	vec2 u = f * f * f * (f * (f * 6.0 - 15.0) + 10.0);
	ivec2 c = ivec2(i);
	float v00 = dot(grad2(c, s), f);
	float v10 = dot(grad2(c + ivec2(1, 0), s), f - vec2(1.0, 0.0));
	float v01 = dot(grad2(c + ivec2(0, 1), s), f - vec2(0.0, 1.0));
	float v11 = dot(grad2(c + ivec2(1, 1), s), f - vec2(1.0, 1.0));
	return 1.414 * mix(mix(v00, v10, u.x), mix(v01, v11, u.x), u.y);
}

// Colour fBm from `lam0` m down, rotated 37° per octave and filtered against the pixel footprint.
float cfbm(vec2 p, float lam0, float foot, uint s, int octaves) {
	const mat2 R = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8));
	float sum = 0.0;
	float amp = 0.5;
	float lam = lam0;
	vec2 q = p;
	for (int k = 0; k < octaves; k++) {
		float w = 1.0 - smoothstep(2.0, 4.0, foot * 2.0 / lam);
		if (w <= 0.0) break;
		sum += w * amp * gnoise(q / lam, s + uint(k) * 7919u);
		q = R * q + vec2(37.1, 11.7) * float(k + 1);
		lam /= 2.07;
		amp *= 0.55;
	}
	return sum;
}

// Embedded gravel/pebble cellular height & gradient: returns (height, d/dx, d/dy, cell_hash).
vec4 pebble_layer(vec2 p, float scale, uint s) {
	vec2 q = p / scale;
	ivec2 ic = ivec2(floor(q));
	vec2 f = fract(q);
	float d1 = 8.0;
	float d2 = 8.0;
	vec2 best_v = vec2(0.0);
	float best_id = 0.0;
	for (int j = -1; j <= 1; j++) {
		for (int i = -1; i <= 1; i++) {
			ivec2 o = ivec2(i, j);
			vec2 rnd = hash2v(ic + o, s);
			vec2 v = vec2(o) + 0.14 + 0.72 * rnd - f;
			float d = dot(v, v);
			if (d < d1) {
				d2 = d1;
				d1 = d;
				best_v = v;
				best_id = rnd.x;
			} else if (d < d2) {
				d2 = d;
			}
		}
	}
	// Only some cells hold proud pebbles (the rest stay flat sand/dust).
	if (best_id <= 0.42) return vec4(0.0, 0.0, 0.0, best_id);
	float r1 = sqrt(max(d1, 1e-6));
	float r2 = sqrt(max(d2, 1e-6));
	float present = smoothstep(0.42, 0.58, best_id);
	float edge = clamp((r2 - r1) * 2.2, 0.0, 1.0);
	float dome = smoothstep(0.46, 0.06, r1) * edge * present;
	// Analytic radial slope pointing away from the pebble centre.
	vec2 dir = best_v / max(r1, 1e-4);
	float slope_mag = smoothstep(0.06, 0.34, r1) * (1.0 - smoothstep(0.34, 0.48, r1)) * present * 2.4;
	return vec4(dome, dir * slope_mag / scale, best_id);
}

// Micro-craterlets for airless regolith (sparse, varied bowls with subtle raised rims): returns (height, d/dx, d/dy, rim_bright).
vec4 micro_craters(vec2 p, float scale, uint s) {
	// Light domain warp breaks any regular lattice spacing.
	vec2 wp = p + vec2(gnoise(p / (scale * 3.7), s + 31u), gnoise(p / (scale * 3.7) + vec2(9.1, 4.7), s + 37u)) * (scale * 0.45);
	vec2 q = wp / scale;
	ivec2 ic = ivec2(floor(q));
	vec2 f = fract(q);
	float h = 0.0;
	vec2 g = vec2(0.0);
	float bright = 0.0;
	for (int j = -1; j <= 1; j++) {
		for (int i = -1; i <= 1; i++) {
			ivec2 o = ivec2(i, j);
			float kind = hash2(ic + o, s + 997u);
			if (kind < 0.72) continue;
			vec2 rnd = hash2v(ic + o, s);
			float cr = 0.14 + 0.24 * ((kind - 0.72) / 0.28);
			vec2 v = f - (vec2(o) + 0.18 + 0.64 * rnd);
			float r2 = dot(v, v);
			float maxR = 1.55 * cr;
			if (r2 > maxR * maxR) continue;
			float r = sqrt(r2);
			float u = r / cr;
			vec2 dir = v / max(r, 1e-4);
			float u2 = 1.0 - u * u;
			float bowl = u < 1.0 ? -u2 * u2 : 0.0;
			float dbowl = u < 1.0 ? 4.0 * u * u2 : 0.0;
			float dr = (u - 1.0) * 3.2;
			float er = exp(-dr * dr);
			float rim = 0.20 * er;
			float drim = -1.28 * dr * er;
			float depth = cr * scale * 0.085;
			h += depth * (bowl + rim);
			g += (depth / (cr * scale)) * (dbowl + drim) * dir;
			bright += smoothstep(1.35, 0.9, u) * smoothstep(0.55, 1.0, u) * 0.09;
		}
	}
	return vec4(h, g, bright);
}

// Catmull-Rom cubic interpolation weights and derivatives (C1-smooth, interpolating at grid vertices).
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
vec4 cr_dw(float t) {
	float t2 = t * t;
	return 0.5 * vec4(
		-1.0 + 4.0 * t - 3.0 * t2,
		-10.0 * t + 9.0 * t2,
		1.0 + 8.0 * t - 9.0 * t2,
		-2.0 * t + 3.0 * t2
	);
}

// Smooth Catmull-Rom height (with curvature drop) and analytic gradient (dh/de, dh/dn) on one grid.
// Uses 4 hardware textureGather quads instead of 16 texelFetch calls (exact same 16 R32F texels).
vec3 bicubic_grid(sampler2D tex, float half_m, vec2 en) {
	int n = textureSize(tex, 0).x;
	float inv_n = 1.0 / float(n);
	float step_m = 2.0 * half_m / float(n - 1);
	vec2 f = clamp((en + half_m) / step_m, vec2(0.0), vec2(float(n - 1) - 1e-4));
	ivec2 c = ivec2(floor(f));
	vec2 t = f - vec2(c);
	vec4 wx = cr_w(t.x);
	vec4 wy = cr_w(t.y);
	vec4 dwx = cr_dw(t.x);
	vec4 dwy = cr_dw(t.y);
	vec4 q00 = textureGather(tex, vec2(c) * inv_n, 0);
	vec4 q10 = textureGather(tex, vec2(c + ivec2(2, 0)) * inv_n, 0);
	vec4 q01 = textureGather(tex, vec2(c + ivec2(0, 2)) * inv_n, 0);
	vec4 q11 = textureGather(tex, vec2(c + ivec2(2, 2)) * inv_n, 0);
	vec4 r0 = vec4(q00.w, q00.z, q10.w, q10.z);
	vec4 r1 = vec4(q00.x, q00.y, q10.x, q10.y);
	vec4 r2 = vec4(q01.w, q01.z, q11.w, q11.z);
	vec4 r3 = vec4(q01.x, q01.y, q11.x, q11.y);
	vec4 rx = vec4(dot(r0, wx), dot(r1, wx), dot(r2, wx), dot(r3, wx));
	float y = dot(rx, wy);
	float dx = dot(vec4(dot(r0, dwx), dot(r1, dwx), dot(r2, dwx), dot(r3, dwx)), wy);
	float dz = dot(rx, dwy);
	return vec3(y - dot(en, en) / (2.0 * uRadius), dx / step_m, dz / step_m);
}

// Height-only Catmull-Rom lookup with 1-cell patch cache: consecutive geometric shadow
// march steps (0.6 m .. ~40 m) stay in the same cell, reusing its 4x4 texels with zero fetches.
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
		// Columns of cache_m store the 4 rows so transpose(cache_m)*wx or vec4(dot...) works directly.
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

// Smooth bilinear lookup (no diagonal triangle split) in one textureGather instruction.
float bilinear_grid_y(sampler2D tex, float half_m, float n_m1, float inv_n, float inv_step, float inv_2R, vec2 en) {
	vec2 f = clamp((en + half_m) * inv_step, vec2(0.0), vec2(n_m1 - 1e-4));
	ivec2 c = min(ivec2(floor(f)), ivec2(int(n_m1) - 1));
	vec2 t = f - vec2(c);
	vec4 q = textureGather(tex, vec2(c + ivec2(1, 1)) * inv_n, 0);
	float y = mix(mix(q.w, q.z, t.x), mix(q.x, q.y, t.x), t.y);
	return y - dot(en, en) * inv_2R;
}

// Blended smooth height + gradient across the near/far seam.
vec3 smooth_terrain(vec2 en) {
	float edge = max(abs(en.x), abs(en.y));
	if (edge < uNearHalf * 0.9) return bicubic_grid(uNearH, uNearHalf, en);
	if (edge < uNearHalf) {
		float t = clamp((edge / uNearHalf - 0.9) / 0.1, 0.0, 1.0);
		float u = t * t * (3.0 - 2.0 * t);
		vec3 hn = bicubic_grid(uNearH, uNearHalf, en);
		vec3 hf = bicubic_grid(uFarH, uFarHalf, en);
		float du = 60.0 * t * (1.0 - t) / uNearHalf;
		vec2 dedge = abs(en.x) >= abs(en.y) ? vec2(sign(en.x), 0.0) : vec2(0.0, sign(en.y));
		vec3 r = mix(hn, hf, u);
		r.yz += (hf.x - hn.x) * du * dedge;
		return r;
	}
	return bicubic_grid(uFarH, uFarHalf, en);
}

// Smooth Catmull-Rom height across the near/far seam (consistent at every raymarch step so
// curved valleys never jump between interpolators).
float smooth_height(vec2 en, float near_m1, float inv_near_n, float inv_near_step,
		float far_m1, float inv_far_n, float inv_far_step, float inv_2R,
		inout int cache_grid, inout ivec2 cache_c, inout mat4 cache_m) {
	float edge = max(abs(en.x), abs(en.y));
	if (edge >= uFarHalf) return -1e9;
	if (edge < uNearHalf * 0.9) return bicubic_grid_y_cached(uNearH, 0, uNearHalf, near_m1, inv_near_n, inv_near_step, inv_2R, en, cache_grid, cache_c, cache_m);
	if (edge < uNearHalf) {
		float u = smoothstep(0.9, 1.0, edge / uNearHalf);
		float hn = bicubic_grid_y_cached(uNearH, 0, uNearHalf, near_m1, inv_near_n, inv_near_step, inv_2R, en, cache_grid, cache_c, cache_m);
		int fg = -1; ivec2 fc = ivec2(-999); mat4 fm = mat4(0.0);
		float hf = bicubic_grid_y_cached(uFarH, 1, uFarHalf, far_m1, inv_far_n, inv_far_step, inv_2R, en, fg, fc, fm);
		return mix(hn, hf, u);
	}
	return bicubic_grid_y_cached(uFarH, 1, uFarHalf, far_m1, inv_far_n, inv_far_step, inv_2R, en, cache_grid, cache_c, cache_m);
}

// SurfaceShadow.visibility, step for step: consistent C1-smooth Catmull-Rom march at every step
// (40 steps, 0.6 m to ~40 km) so hills and craters cast smooth, stipple-free shadows with zero triangle snapping.
float sun_visibility(vec3 p, vec3 sun, float near_m1, float inv_near_n, float inv_near_step,
		float far_m1, float inv_far_n, float inv_far_step, float inv_2R) {
	if (sun.y <= -uSunAng) return 0.0;
	vec2 horiz = vec2(-sun.x, sun.z);
	float inv_2sun = 1.0 / (2.0 * uSunAng);
	float vis = 1.0;
	float t = 0.6;
	int cache_grid = -1;
	ivec2 cache_c = ivec2(-999);
	mat4 cache_m = mat4(0.0);
	for (int k = 0; k < 40; k++) {
		vec2 q = p.xz + horiz * t;
		float ray = p.y + sun.y * t;
		if (ray > uTop) break;
		if (max(abs(q.x), abs(q.y)) >= uFarHalf) break;
		float ground = smooth_height(q, near_m1, inv_near_n, inv_near_step, far_m1, inv_far_n, inv_far_step, inv_2R, cache_grid, cache_c, cache_m);
		float rise = (ground + 0.05 + 0.002 * t - ray) / t;
		vis = min(vis, clamp(0.5 - rise * inv_2sun, 0.0, 1.0));
		if (vis <= 0.0) return 0.0;
		t *= 1.32;
	}
	return smoothstep(0.0, 1.0, vis);
}

float sample_vis_grid(sampler2D tex, float half_m, vec2 en) {
	float inv_n = 1.0 / float(textureSize(tex, 0).x);
	vec2 uv = clamp(en / (2.0 * half_m) + 0.5, vec2(0.0), vec2(1.0));
	return textureLod(tex, uv * (1.0 - inv_n) + 0.5 * inv_n, 0.0).r;
}

float sample_shadow_map(vec2 en, vec3 sun) {
	if (sun.y <= -uSunAng) return 0.0;
	float edge = max(abs(en.x), abs(en.y));
	if (edge >= uFarHalf) return 1.0;
	if (edge < uNearHalf * 0.9) return sample_vis_grid(uNearVis, uNearHalf, en);
	if (edge < uNearHalf) {
		float u = smoothstep(0.9, 1.0, edge / uNearHalf);
		return mix(sample_vis_grid(uNearVis, uNearHalf, en), sample_vis_grid(uFarVis, uFarHalf, en), u);
	}
	return sample_vis_grid(uFarVis, uFarHalf, en);
}

void vertex() {
	vPlace = vec3(UV.x, UV2.x, UV.y);
	vNormalL = NORMAL;
	vChannel = UV2.y;
}

void fragment() {
	vec2 p = vPlace.xz;
	// Take derivatives under uniform quad control flow before rim/altitude dither discard.
	float foot = max(length(fwidth(p)), 1e-4);
	float rim = smoothstep(0.86, 0.99, max(abs(p.x), abs(p.y)) / uFarHalf);
	float gone = max(rim, smoothstep(8000.0, 15000.0, uOver));
	if (gone > 0.0) {
		uvec2 fc = uvec2(FRAGCOORD.xy);
		float dither = float(pcg2d(fc).x & 255u) / 255.0;
		if (dither < gone) discard;
	}

	float dist = length(VERTEX);
	int near_n = textureSize(uNearH, 0).x;
	int far_n = textureSize(uFarH, 0).x;
	float near_m1 = float(near_n - 1);
	float far_m1 = float(far_n - 1);
	float inv_near_n = 1.0 / float(near_n);
	float inv_far_n = 1.0 / float(far_n);
	float inv_near_step = near_m1 / (2.0 * uNearHalf);
	float inv_far_step = far_m1 / (2.0 * uFarHalf);
	float inv_2R = 1.0 / (2.0 * uRadius);

	// Smooth Catmull-Rom height (drop included) and exact analytic macro gradient: eliminates
	// diagonal mesh Mach-band creases and triangle-by-triangle shadow snapping.
	vec3 macro = smooth_terrain(p);
	float here_y = macro.x;
	vec2 macro_slope = macro.yz - p / uRadius;
	vec3 macro_n = normalize(vec3(macro_slope.x, 1.0, -macro_slope.y));
	float slope = 1.0 - clamp(macro_n.y, 0.0, 1.0);

	bool near = abs(p.x) < uNearHalf && abs(p.y) < uNearHalf;
	float spacing = near ? 2.0 * uNearHalf / near_m1 : 2.0 * uFarHalf / far_m1;

	// Sub-grid relief from half a cell down using quintic gradient noise (no pillowy value-noise lumps),
	// calibrated to the world's measured Hurst roughness ν(ℓ) = ν_cell (ℓ / L_cell)^H.
	float kappa = sqrt(1.0 - exp2(-2.0 * (1.0 - uHurst))) / 1.35;
	vec2 grad = vec2(0.0);
	float relief_h = 0.0;
	float lam = spacing * 0.5;
	float inv_lam = 1.0 / lam;
	float a = kappa * uRoughCell * pow(lam / uCellM, uHurst);
	float h_step = exp2(-uHurst);
	float p65 = 1.0;
	// Incremental 0.71 rad rotation per octave avoids 24 cos/sin calls per fragment.
	vec2 cs = vec2(1.0, 0.0);
	const vec2 DROT = vec2(0.7583618759952078, 0.6518337710215366);
	for (int k = 0; k < 12; k++) {
		float w = smoothstep(1.6, 4.2, lam / foot);
		if (w <= 0.0) break;
		// Keep fine geological waves disciplined so micro-details (ripples/pebbles/grit) carry close-up crunch.
		float damp = mix(0.55, 1.0, smoothstep(0.8, 12.0, lam));
		mat2 rot = mat2(vec2(cs.x, cs.y), vec2(-cs.y, cs.x));
		vec3 nz = gnoise_d((rot * p) * inv_lam, uint(k) * 92821u + 17u);
		float wd = w * damp;
		grad += (wd * a * inv_lam) * (transpose(rot) * nz.yz);
		relief_h += wd * nz.x * p65;
		lam *= 0.5;
		inv_lam *= 2.0;
		a *= h_step;
		p65 *= 0.65;
		cs = vec2(cs.x * DROT.x - cs.y * DROT.y, cs.x * DROT.y + cs.y * DROT.x);
	}

	// --- Macro biome & regolith colour (domain-warped, footprint-filtered).
	vec2 warp = vec2(cfbm(p, 6000.0, foot, 41u, 3), cfbm(p + vec2(5200.0, 1300.0), 6000.0, foot, 43u, 3)) * 900.0;
	vec2 pw = p + warp;
	float big = cfbm(pw, 12000.0, foot, 3u, 4) * 0.55 + 0.5;
	float mid = cfbm(pw + vec2(910.0, 270.0), 700.0, foot, 5u, 6) * 0.7 + 0.5;
	float keep = 1.0 - smoothstep(2.0, 4.0, foot * 2.0 / 700.0);
	float soft = mix(0.5, 0.0, keep);
	float range = uAirless > 0.5 ? 0.45 : 1.0;
	float rock_mix = range * smoothstep(0.30 - soft, 0.70 + soft, big * 0.75 + mid * 0.25);
	float soil_mask = smoothstep(0.36 - soft, 0.76 + soft, mid) * (1.0 - smoothstep(0.06, 0.26, slope));
	vec3 col = mix(uRockA, uRockB, rock_mix);
	col = mix(col, uSoil, range * soil_mask);

	// --- Steep-slope exposed bedrock strata & angular rock fractures.
	float rock_expose = smoothstep(0.14, 0.36, slope);
	float strata_fade = smoothstep(1.5, 5.0, 2.5 / foot);
	if (rock_expose > 0.01 && strata_fade > 0.01) {
		float y_warp = vPlace.y + gnoise(p / 18.0, 211u) * 3.5 + gnoise(p / 3.2, 223u) * 0.55;
		float band = sin(y_warp * 1.45) * 0.5 + 0.5;
		float fine_band = sin(y_warp * 5.2 + gnoise(p / 1.4, 227u)) * 0.5 + 0.5;
		float strata_k = mix(band, fine_band, 0.35);
		col *= mix(1.0, 0.84 + 0.28 * strata_k, rock_expose * strata_fade * 0.75);
		vec3 frac_n = gnoise_d(p / 1.8 + vec2(y_warp * 0.25), 229u);
		grad += frac_n.yz * (0.28 * rock_expose * strata_fade);
	}

	// --- Geological close-up micro-layers: wind ripples (air), micro-craters (airless), gravel/pebbles, mineral grain.
	float micro_ao = clamp(0.88 + 0.14 * relief_h, 0.74, 1.0);
	float soil_flat = (1.0 - smoothstep(0.08, 0.25, slope)) * (1.0 - smoothstep(0.2, 0.6, uGreenTop > 0.0 ? 1.0 - smoothstep(uGreenTop - 500.0, uGreenTop, vPlace.y) : 0.0));

	// 1. Aeolian sand ripples on flat sandy drift patches under air (organic, meandering, broken up by gravel flats).
	if (uAirless < 0.5) {
		float r_fade1 = smoothstep(1.8, 5.0, 0.85 / foot) * soil_flat;
		float r_fade2 = smoothstep(1.8, 5.0, 0.24 / foot) * soil_flat;
		if (r_fade1 > 0.01) {
			// Gently drift the wind direction across the landscape so ripples never look like parallel corduroy.
			float drift_ang = 0.60 + 0.45 * gnoise(p * 0.025, 307u);
			vec2 wind_dir = vec2(cos(drift_ang), sin(drift_ang));
			vec2 wind_t = vec2(-wind_dir.y, wind_dir.x);
			float along = dot(p, wind_dir);
			float across = dot(p, wind_t);
			float meander = gnoise(vec2(along * 0.14, across * 0.30), 311u) * 2.8
				+ gnoise(vec2(along * 0.55, across * 0.95), 313u) * 0.65;
			float phase = along * 6.8 + meander;
			// Asymmetric windward/lee ripple profile.
			float r_val = sin(phase + 0.34 * sin(phase));
			float dr = cos(phase + 0.34 * sin(phase)) * (1.0 + 0.34 * cos(phase));
			// Break ripples into organic drifted sand patches separated by coarser lag-gravel plains.
			float patch_m = smoothstep(0.42, 0.78, 0.5 + 0.5 * gnoise(p * 0.11 + vec2(3.1, 7.4), 317u)
				+ 0.25 * gnoise(p * 0.37, 319u));
			float w1 = r_fade1 * patch_m;
			grad += wind_dir * (dr * 0.135 * w1);
			micro_ao *= mix(1.0, 0.91 + 0.09 * (0.5 + 0.5 * r_val), w1);
			col *= mix(1.0, 0.96 + 0.09 * (0.5 + 0.5 * r_val), w1 * 0.85);
			if (r_fade2 > 0.01) {
				float phase2 = along * 22.0 + meander * 2.0 + gnoise(p * 1.5, 331u) * 1.4;
				float dr2 = cos(phase2 + 0.28 * sin(phase2)) * (1.0 + 0.28 * cos(phase2));
				grad += wind_dir * (dr2 * 0.075 * r_fade2 * patch_m);
			}
		}
	} else {
		// 2. Sparse multi-scale micro-craterlets on airless regolith.
		float c_fade0 = smoothstep(1.8, 5.0, 8.5 / foot);
		float c_fade1 = smoothstep(1.8, 5.0, 2.4 / foot);
		float c_fade2 = smoothstep(1.8, 5.0, 0.75 / foot);
		if (c_fade0 > 0.01) {
			vec4 mc0 = micro_craters(p, 8.5, 401u);
			grad += mc0.yz * c_fade0 * 0.70;
			micro_ao *= mix(1.0, clamp(1.0 + mc0.x * 0.30, 0.84, 1.04), c_fade0);
			col *= 1.0 + mc0.w * c_fade0;
		}
		if (c_fade1 > 0.01) {
			vec4 mc1 = micro_craters(p + vec2(17.3, 9.1), 2.4, 409u);
			grad += mc1.yz * c_fade1 * 0.55;
			micro_ao *= mix(1.0, clamp(1.0 + mc1.x * 0.9, 0.84, 1.03), c_fade1);
			col *= 1.0 + mc1.w * c_fade1 * 0.7;
		}
		if (c_fade2 > 0.01) {
			vec4 mc2 = micro_craters(p + vec2(43.7, 29.3), 0.75, 419u);
			grad += mc2.yz * c_fade2 * 0.35;
			micro_ao *= mix(1.0, clamp(1.0 + mc2.x * 1.8, 0.88, 1.02), c_fade2);
		}
	}

	// 3. Embedded pebbles & lag gravel (2 scales, fading cleanly with pixel footprint).
	float dry_mask = (uGreenTop > 0.0) ? smoothstep(uGreenTop - 400.0, uGreenTop, vPlace.y) : 1.0;
	float peb1_w = smoothstep(1.8, 5.0, 0.24 / foot) * dry_mask;
	float peb2_w = smoothstep(1.8, 5.0, 0.065 / foot) * dry_mask;
	if (peb1_w > 0.01) {
		vec4 pb1 = pebble_layer(p, 0.24, 503u);
		float patch_g = smoothstep(0.15, 0.70, 0.5 + 0.5 * gnoise(p * 0.35, 509u));
		float w = peb1_w * mix(0.45, 1.0, patch_g);
		grad += pb1.yz * (0.045 * w);
		// Slight stone albedo variation + crevice darkening at the pebble-sand seam.
		float seam_ao = 1.0 - 0.22 * smoothstep(0.02, 0.18, pb1.x) * (1.0 - smoothstep(0.25, 0.65, pb1.x));
		micro_ao *= mix(1.0, seam_ao, w);
		vec3 stone_col = mix(uRockB * 0.85, uRockA * 1.12, pb1.w);
		col = mix(col, stone_col, smoothstep(0.18, 0.55, pb1.x) * w * 0.55);
	}
	if (peb2_w > 0.01) {
		vec4 pb2 = pebble_layer(p + vec2(11.4, 7.9), 0.065, 521u);
		grad += pb2.yz * (0.016 * peb2_w);
		float grain_tone = 0.86 + 0.28 * pb2.w;
		col = mix(col, col * grain_tone, smoothstep(0.15, 0.5, pb2.x) * peb2_w * 0.45);
		micro_ao *= mix(1.0, 0.90 + 0.10 * pb2.x, peb2_w * 0.6);
	}

	// 4. Crisp high-frequency granular mineral grit (eliminates any smooth/clay look up close).
	float grit_w1 = smoothstep(1.6, 4.5, 0.08 / foot);
	float grit_w2 = smoothstep(1.6, 4.5, 0.022 / foot);
	if (grit_w1 > 0.01) {
		vec3 g1 = gnoise_d(p / 0.08, 601u);
		grad += g1.yz * (0.022 * grit_w1);
		col *= 1.0 + 0.11 * g1.x * grit_w1;
		micro_ao *= 1.0 - 0.08 * clamp(-g1.x, 0.0, 1.0) * grit_w1;
	}
	if (grit_w2 > 0.01) {
		vec3 g2 = gnoise_d(p / 0.022 + vec2(3.7, 8.1), 607u);
		grad += g2.yz * (0.0085 * grit_w2);
		col *= 1.0 + 0.09 * g2.x * grit_w2;
	}

	// --- Vegetation, rivers, snow (unchanged physical rules).
	if (uGreenTop > 0.0) {
		float g = (1.0 - smoothstep(uGreenTop - 500.0, uGreenTop, vPlace.y)) * (1.0 - smoothstep(0.2, 0.55, slope));
		col = mix(col, uGreen, g);
	}
	if (uRivers > 0.5) {
		float wet = smoothstep(6.0, 7.2, vChannel + (mid - 0.5) * 0.3);
		col = mix(col, vec3(0.03, 0.06, 0.09), wet * 0.9);
	}
	float snow = smoothstep(uSnowLine - 220.0, uSnowLine + 160.0, vPlace.y + (mid - 0.5) * 240.0) * (1.0 - smoothstep(0.35, 0.65, slope));
	col = mix(col, vec3(0.82, 0.85, 0.9), snow);

	// --- Topographic context: hollows vs highs 1.2 km around (only used under air).
	if (uAirless < 0.5) {
		const vec2 OFF6[6] = vec2[6](
			vec2( 1146.4038,   354.6242),
			vec2(  266.0772,  1170.1294),
			vec2( -880.3266,   815.5052),
			vec2(-1146.4038,  -354.6242),
			vec2( -266.0772, -1170.1294),
			vec2(  880.3266,  -815.5052)
		);
		float around = 0.0;
		for (int k = 0; k < 6; k++) {
			vec2 q = p + OFF6[k];
			float qedge = max(abs(q.x), abs(q.y));
			float hq = (qedge < uNearHalf) ? bilinear_grid_y(uNearH, uNearHalf, near_m1, inv_near_n, inv_near_step, inv_2R, q)
				: ((qedge < uFarHalf) ? bilinear_grid_y(uFarH, uFarHalf, far_m1, inv_far_n, inv_far_step, inv_2R, q) : here_y);
			around += hq;
		}
		float rel = here_y - around * (1.0 / 6.0);
		col *= mix(1.0, 0.78, smoothstep(-12.0, -70.0, rel));
		col *= 1.0 + 0.07 * smoothstep(30.0, 120.0, rel);
	} else {
		col *= 1.0 + 0.25 * smoothstep(0.15, 0.45, slope);
	}

	// Fresh craters on airless worlds: bright ejecta blanket & rays.
	for (int i = 0; i < uCraterN; i++) {
		vec4 c = uCraters[i];
		vec2 dv = p - c.xy;
		float d = length(dv) / c.z;
		if (d > 13.0) continue;
		vec2 round_it = dv / max(length(dv), 1e-3);
		uint cs = uint(c.w);
		float blanket = 1.0 - smoothstep(1.0, 2.5, d);
		float rays = smoothstep(0.35, 0.75, 0.5 + 0.5 * gnoise(round_it * 7.0, cs) + 0.25 * gnoise(round_it * (23.0 + d * 0.4), cs + 7u));
		rays = mix(rays, 0.5, smoothstep(0.05, 0.25, foot * 23.0 / max(length(dv), 1e-3)));
		float fall = exp(-max(d - 1.0, 0.0) / 4.0) * smoothstep(13.0, 6.0, d);
		col *= 1.0 + 0.55 * blanket + 0.45 * rays * fall * step(1.0, d);
	}

	// Medium-scale patchy regolith variation (±15%, filtered by footprint).
	float patchy = cfbm(p + vec2(3100.0, 700.0), 300.0, foot, 71u, 6);
	col *= 1.0 + 0.3 * patchy;

	// Soft-clamp sub-grid slope to physical angle-of-repose (~32°) so noise spikes never create unnatural
	// overhanging micro-cliffs or ink-black puddles on sunlit slopes under a low Sun.
	float g_len = length(grad);
	vec2 clamped_grad = grad / (1.0 + g_len * 1.15);
	// Assemble final normal from smooth Catmull-Rom macro normal + filtered micro-relief gradient.
	vec3 nm = normalize(vec3(macro_slope.x + clamped_grad.x, 1.0, -(macro_slope.y + clamped_grad.y)));

	// Dunes past the near grid.
	if (uDunes.x > 0.0) {
		float across = dot(p, uDuneAcross);
		float meander = 0.25 * gnoise(p / (uDunes.z * 12.0), 61u) * uDunes.z;
		float u = (across + meander) / uDunes.z;
		float d = abs(fract(u) - 0.5) * uDunes.z / (0.5 * uDunes.y);
		float ridge = d < 1.0 ? pow(cos(d * 1.5707963), 2.0) : 0.0;
		float seen = 1.0 - smoothstep(0.25, 0.5, foot / uDunes.z);
		float shade = mix(uDunes.y / uDunes.z * 0.5, ridge, seen);
		float far_k = near ? 0.0 : 1.0;
		col *= 1.0 - 0.35 * shade * uDunes.w;
		if (far_k > 0.0 && seen > 0.0) {
			float dd = d < 1.0 ? -sin(d * 3.1415927) * 1.5707963 / (0.5 * uDunes.y) * sign(fract(u) - 0.5) : 0.0;
			vec2 g2 = uDuneAcross * dd * uDunes.x * seen * uDunes.w;
			nm = normalize(nm + vec3(g2.x, 0.0, -g2.y));
		}
	}
	NORMAL = normalize((VIEW_MATRIX * MODEL_MATRIX * vec4(nm, 0.0)).xyz);
	vMacroView = normalize((VIEW_MATRIX * MODEL_MATRIX * vec4(macro_n, 0.0)).xyz);
	vMicroAO = micro_ao;

	// Subtle stochastic mineral glint mask (only up close on dry regolith/sand, zero aliasing far off).
	float glint_fade = (1.0 - smoothstep(0.008, 0.03, foot)) * dry_mask * (1.0 - snow);
	vGlintMask = glint_fade > 0.0 ? glint_fade * smoothstep(0.965, 0.998, hash2(ivec2(floor(p / 0.015)), 733u)) : 0.0;

	if (rim > 0.0) col = mix(col, uPatchCol, rim * 0.5);
	ALBEDO = col;
	ROUGHNESS = 1.0;

	// Smooth Catmull-Rom shadow visibility (cached GPU map when available, inline march fallback).
	vec3 sun = normalize(uSunDir);
	vSunVis = uShadowMap > 0.5 ? sample_shadow_map(p, sun)
		: sun_visibility(vec3(p.x, here_y, p.y), sun, near_m1, inv_near_n, inv_near_step, far_m1, inv_far_n, inv_far_step, inv_2R);
	vSunView = normalize((VIEW_MATRIX * MODEL_MATRIX * vec4(sun, 0.0)).xyz);

	// Skylight modulated by micro-AO so crevices and ripple troughs feel genuinely grounded.
	EMISSION = ALBEDO * uFillTint * uSkyI * (0.55 + 0.45 * nm.y) * vMicroAO * smoothstep(-0.18, 0.05, uSunDir.y);
	if (uHasAir > 0.5) {
		float dh = max(uEye, 1.0);
		float mean_rho = uScaleH * (1.0 - exp(-dh / uScaleH)) / dh;
		float fog = 1.0 - exp(-uDensity * dist * mean_rho);
		ALBEDO *= 1.0 - fog;
		EMISSION = EMISSION * (1.0 - fog) + uHaze * (0.35 + 0.75 * max(nm.y, 0.0)) * fog * smoothstep(-0.12, 0.08, uSunDir.y);
	}
}

void light() {
	float vis = dot(LIGHT, vSunView) > 0.9999 ? vSunVis : 1.0;
	if (vis > 0.0) {
		float nl = max(dot(NORMAL, LIGHT), 0.0);
		float nv = max(dot(NORMAL, VIEW), 1e-3);
		float macro_nl = max(dot(vMacroView, LIGHT), 0.0);
		float f;
		if (uAirless > 0.5) {
			// Lommel–Seeliger over Lambert with Hapke shadow-hiding opposition surge (half-angle identity).
			float cg = clamp(dot(LIGHT, VIEW), -1.0, 1.0);
			float tan_half = sqrt(max((1.0 - cg) / max(1.0 + cg, 1e-6), 0.0));
			const float INV_SURGE_30 = 1.0 / (1.0 + 1.8 / (1.0 + 0.26794919 / 0.071));
			f = 2.0 / (nl + nv + 1e-4) * (1.0 + 1.8 / (1.0 + tan_half * (1.0 / 0.071))) * INV_SURGE_30;
		} else {
			// Matte dry-regolith Oren–Nayar at σ = 0.52 rad, normalised to Lambert at normal incidence.
			// sin(max(ti,tr))*tan(min(ti,tr)) == sqrt((1-nl^2)*(1-nv^2)) / max(nl, nv).
			const float S2 = 0.52 * 0.52;
			const float A = 1.0 - 0.5 * S2 / (S2 + 0.33);
			const float B_OVER_A = (0.45 * S2 / (S2 + 0.09)) / A;
			vec3 lp = normalize(LIGHT - NORMAL * nl + vec3(1e-5));
			vec3 vp = normalize(VIEW - NORMAL * nv + vec3(1e-5));
			float cphi = max(dot(lp, vp), 0.0);
			float s_term = sqrt(max((1.0 - nl * nl) * (1.0 - nv * nv), 0.0)) / max(nl, nv);
			f = 1.0 + B_OVER_A * cphi * s_term;
		}
		// Soft diffuse regolith multiple-scattering bounce into sunlit micro-troughs: scaled to the
		// Lommel-Seeliger/Oren-Nayar macro luminance so sunlit regolith bumps shade naturally in charcoal
		// instead of snapping to pitch-black ink puddles, while true macro shadows (vis == 0) stay deep.
		float macro_lit = uAirless > 0.5 ? (2.0 * macro_nl / (macro_nl + nv + 0.08)) : macro_nl;
		float micro_bounce = macro_lit * (uAirless > 0.5 ? 0.24 : 0.12) * (1.0 - smoothstep(0.0, 0.22, nl));
		// Tiny close-range quartz/mineral grain sparkle on lit sand & regolith.
		float glint = 0.0;
		if (vGlintMask > 0.0 && nl > 0.02) {
			vec3 h_vec = normalize(LIGHT + VIEW);
			glint = vGlintMask * pow(max(dot(NORMAL, h_vec), 0.0), 48.0) * 0.45;
		}
		DIFFUSE_LIGHT += ((nl * f + micro_bounce) * vMicroAO + glint) * vis * ATTENUATION * LIGHT_COLOR / PI;
	}
}
