// PHOTOREALISTIC PLANETARY ROCKS (SiteRocks): angular fractured boulders & cobbles rendered with 3D
// procedural stratification, ridged mineral fracture seams, fine vesicular pitting, top-settled regolith
// dust, sand-burial contact collar + AO, terrain macro-shadowing, and true matte regolith BRDF
// (Lommel-Seeliger/Hapke on airless worlds, Oren-Nayar under air) — zero plastic specular sheen.
shader_type spatial;
render_mode specular_disabled;

uniform vec3 uRockA = vec3(0.22, 0.18, 0.15);
uniform vec3 uRockB = vec3(0.14, 0.12, 0.11);
uniform vec3 uSoil = vec3(0.32, 0.24, 0.18);
uniform vec3 uHaze = vec3(0.4, 0.3, 0.2);
uniform vec3 uSunDir = vec3(0.0, 1.0, 0.0);
uniform float uDensity = 2.6e-5;
uniform float uScaleH = 8500.0;
uniform float uEye = 1.0;
uniform float uHasAir = 1.0;
uniform float uSkyI = 0.35;
uniform vec3 uFillTint = vec3(1.0);
uniform float uAirless = 0.0;
// Terrain height textures for macro self-shadowing (so rocks inside a mountain shadow are darkened too).
uniform sampler2D uNearH : filter_nearest, repeat_disable;
uniform sampler2D uFarH : filter_nearest, repeat_disable;
uniform sampler2D uNearVis : filter_linear, repeat_disable;
uniform sampler2D uFarVis : filter_linear, repeat_disable;
uniform float uShadowMap = 0.0;
uniform float uNearHalf = 3200.0;
uniform float uFarHalf = 60000.0;
uniform float uRadius = 6.371e6;
uniform float uTop = 1.0e4;
uniform float uSunAng = 0.00465;
// Site group's orthonormal basis in LocalView world space (identity during SurfaceVisit, rotated during landings).
uniform mat3 uSiteBasis = mat3(1.0);
uniform vec3 uSiteOrigin = vec3(0.0);

varying vec3 vObjPos;
varying vec3 vSitePos;
varying vec3 vSiteNormal;
varying vec4 vCustom;     // (seed_x, seed_y, dust_bias, strata_tilt)
varying vec3 vInstTint;
varying vec2 vRockUv;     // x = ridge/edge convexity, y = height above buried base [0..1]
varying float vSunVis;
varying vec3 vSunView;
varying float vAO;

uvec3 pcg3d(uvec3 v) {
	v = v * 1664525u + 1013904223u;
	v.x += v.y * v.z; v.y += v.z * v.x; v.z += v.x * v.y;
	v ^= v >> 16u;
	v.x += v.y * v.z; v.y += v.z * v.x; v.z += v.x * v.y;
	return v;
}

float hash3(ivec3 p) {
	return float(pcg3d(uvec3(p + ivec3(4096))).x) * (1.0 / 4294967295.0);
}

float vnoise3(vec3 p) {
	vec3 i = floor(p);
	vec3 f = p - i;
	vec3 u = f * f * f * (f * (f * 6.0 - 15.0) + 10.0);
	ivec3 c = ivec3(i);
	float n000 = hash3(c + ivec3(0, 0, 0));
	float n100 = hash3(c + ivec3(1, 0, 0));
	float n010 = hash3(c + ivec3(0, 1, 0));
	float n110 = hash3(c + ivec3(1, 1, 0));
	float n001 = hash3(c + ivec3(0, 0, 1));
	float n101 = hash3(c + ivec3(1, 0, 1));
	float n011 = hash3(c + ivec3(0, 1, 1));
	float n111 = hash3(c + ivec3(1, 1, 1));
	return mix(
		mix(mix(n000, n100, u.x), mix(n010, n110, u.x), u.y),
		mix(mix(n001, n101, u.x), mix(n011, n111, u.x), u.y),
		u.z
	);
}

float fbm3(vec3 p) {
	float s = 0.0;
	float a = 0.5;
	for (int k = 0; k < 3; k++) {
		s += a * vnoise3(p);
		p = p * 2.11 + vec3(13.7, 29.3, 7.1);
		a *= 0.5;
	}
	return s;
}

// Fast ridged noise in [0, 1] where near-zero values form sharp natural geological fracture seams.
float ridged3(vec3 p) {
	float n1 = abs(vnoise3(p) * 2.0 - 1.0);
	float n2 = abs(vnoise3(p * 2.17 + vec3(7.3, 19.1, 3.7)) * 2.0 - 1.0);
	return n1 * 0.68 + n2 * 0.32;
}

float bilinear_grid_y(sampler2D tex, float half_m, float n_m1, float inv_n, float inv_step, float inv_2R, vec2 en) {
	vec2 f = clamp((en + half_m) * inv_step, vec2(0.0), vec2(n_m1 - 1e-4));
	ivec2 c = min(ivec2(floor(f)), ivec2(int(n_m1) - 1));
	vec2 t = f - vec2(c);
	vec4 q = textureGather(tex, vec2(c + ivec2(1, 1)) * inv_n, 0);
	float y = mix(mix(q.w, q.z, t.x), mix(q.x, q.y, t.x), t.y);
	return y - dot(en, en) * inv_2R;
}

// Fast per-vertex macro terrain shadow test for rocks (site frame: x west, y up, z north).
float rock_terrain_vis(vec3 site_p, vec3 sun) {
	if (sun.y <= -uSunAng) return 0.0;
	int near_n = textureSize(uNearH, 0).x;
	int far_n = textureSize(uFarH, 0).x;
	float near_m1 = float(near_n - 1);
	float far_m1 = float(far_n - 1);
	float inv_near_n = 1.0 / float(near_n);
	float inv_far_n = 1.0 / float(far_n);
	float inv_near_step = near_m1 / (2.0 * uNearHalf);
	float inv_far_step = far_m1 / (2.0 * uFarHalf);
	float inv_2R = 1.0 / (2.0 * uRadius);
	float inv_2sun = 1.0 / (2.0 * uSunAng);
	vec2 horiz = vec2(-sun.x, sun.z);
	vec2 en = vec2(-site_p.x, site_p.z);
	float vis = 1.0;
	float t = 1.5;
	for (int k = 0; k < 20; k++) {
		vec2 q = en + horiz * t;
		float ray = site_p.y + sun.y * t;
		if (ray > uTop) break;
		float edge = max(abs(q.x), abs(q.y));
		if (edge >= uFarHalf) break;
		float ground = (edge < uNearHalf)
			? bilinear_grid_y(uNearH, uNearHalf, near_m1, inv_near_n, inv_near_step, inv_2R, q)
			: bilinear_grid_y(uFarH, uFarHalf, far_m1, inv_far_n, inv_far_step, inv_2R, q);
		float rise = (ground + 0.08 + 0.002 * t - ray) / t;
		vis = min(vis, clamp(0.5 - rise * inv_2sun, 0.0, 1.0));
		if (vis <= 0.0) return 0.0;
		t *= 1.55;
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
	vObjPos = VERTEX;
	vRockUv = UV;
	vCustom = INSTANCE_CUSTOM;
	vInstTint = COLOR.rgb;
	vec3 inst_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz - uSiteOrigin;
	mat3 inv_site = transpose(uSiteBasis);
	vSitePos = inv_site * inst_world;
	mat3 normal_world = transpose(inverse(mat3(MODEL_MATRIX)));
	vSiteNormal = normalize(inv_site * (normal_world * NORMAL));
	vec3 sun = normalize(uSunDir);
	vSunVis = uShadowMap > 0.5 ? sample_shadow_map(vec2(-vSitePos.x, vSitePos.z), sun)
		: rock_terrain_vis(vSitePos, sun);
}

void fragment() {
	float dist = length(VERTEX);
	vec3 sn = normalize(vSiteNormal);
	// Per-instance seeded 3D coordinates (stretched vertically for natural bedding / slab stratification).
	vec3 seed_off = vec3(vCustom.x * 23.7, vCustom.y * 19.3, (vCustom.x + vCustom.y) * 13.1);
	vec3 q = vObjPos * 1.35 + seed_off;
	float tilt = vCustom.w;

	// Screen-space procedural footprint so unresolved noise fades cleanly toward its mean on tiny rocks.
	float q_fw = max(length(fwidth(q)), 1e-4);
	float strata_keep = 1.0 - smoothstep(0.18, 0.55, q_fw * 1.35);
	float grain_keep = 1.0 - smoothstep(0.22, 0.70, q_fw * 7.5);
	float pits_keep = 1.0 - smoothstep(0.20, 0.65, q_fw * 14.5);

	float detail_k = 1.0 - smoothstep(14.0, 55.0, dist);
	float macro_var = fbm3(q * 1.4 + vec3(4.1, 8.3, 2.7));
	// Sparse natural fracture seams (2-4 per boulder, NOT a cobblestone grid) + subtle sedimentary bedding.
	float crack = strata_keep > 0.0 ? mix(0.85, smoothstep(0.04, 0.24, ridged3(q * vec3(1.15, 0.85, 1.15) + vec3(macro_var * 0.55))), strata_keep) : 0.85;
	float strata = strata_keep > 0.0 ? mix(0.5, sin((vObjPos.y * cos(tilt) + vObjPos.x * sin(tilt)) * 8.5 + macro_var * 3.8) * 0.5 + 0.5, strata_keep) : 0.5;
	float grain = grain_keep > 0.0 ? mix(0.5, fbm3(q * 7.5), grain_keep) : 0.5;
	// Fine basalt vesicles / weathered micro-pitting (subtle dark pores, never loud outlines).
	float pits = pits_keep > 0.0 ? mix(0.92, smoothstep(0.18, 0.42, vnoise3(q * 14.5 + vec3(2.3, 6.7, 1.1))), pits_keep) : 0.92;
	float h0 = 0.34 * crack + 0.26 * strata + 0.22 * grain + 0.18 * pits;

	if (detail_k > 0.01) {
		vec3 dpdx = dFdx(VERTEX);
		vec3 dpdy = dFdy(VERTEX);
		float dhdx = dFdx(h0);
		float dhdy = dFdy(h0);
		vec3 n_view = normalize(NORMAL);
		vec3 r1 = cross(dpdy, n_view);
		vec3 r2 = cross(n_view, dpdx);
		float det = dot(dpdx, r1);
		vec3 surf_grad = sign(det) * (dhdx * r1 + dhdy * r2);
		float bump_strength = 0.44 * detail_k;
		NORMAL = normalize(abs(det) * n_view - bump_strength * surf_grad);
	}

	// Base mineral rock palette: dark weathered basalt/sedimentary rock with subtle mineral banding.
	vec3 rock_col = mix(uRockB * 0.72, uRockA * 1.04, clamp(macro_var * 0.75 + strata * 0.35, 0.0, 1.0));
	rock_col *= vInstTint;
	// Subtle chipped-edge highlight along sharp cleavage ridges.
	float edge_wear = smoothstep(0.50, 0.90, vRockUv.x) * (0.65 + 0.35 * grain);
	rock_col = mix(rock_col, rock_col * 1.22 + vec3(0.01), edge_wear * 0.45);
	// Soft crevice & vesicle occlusion (subtle, natural, never harsh black grid lines).
	float cavity_ao = mix(0.72, 1.0, crack) * mix(0.84, 1.0, pits);
	// Upward-facing surfaces collect settled regolith dust matching the ground soil.
	float up_dust = smoothstep(0.28, 0.76, sn.y + (macro_var - 0.5) * 0.35 + (1.0 - crack) * 0.15);
	up_dust *= clamp(vCustom.z, 0.25, 0.92);
	rock_col = mix(rock_col, uSoil * (0.90 + 0.20 * grain), up_dust * (uAirless > 0.5 ? 0.58 : 0.76));

	// Sand-burial contact skirt & grounded AO at the rock's base (UV.y = 0 at base, 1 at crown).
	float base_skirt = 1.0 - smoothstep(0.02, 0.30, vRockUv.y);
	rock_col = mix(rock_col, uSoil * 0.92, base_skirt * 0.76);
	float contact_ao = mix(0.56, 1.0, smoothstep(0.0, 0.32, vRockUv.y));
	vAO = cavity_ao * contact_ao;

	// Crisp fine mineral speckle up close.
	rock_col *= mix(1.0, 0.88 + 0.24 * grain, detail_k);

	ALBEDO = rock_col;
	ROUGHNESS = 1.0;

	vec3 sun = normalize(uSunDir);
	vSunView = normalize((VIEW_MATRIX * vec4(uSiteBasis * sun, 0.0)).xyz);

	EMISSION = ALBEDO * uFillTint * uSkyI * (0.52 + 0.48 * max(sn.y, 0.0)) * vAO * smoothstep(-0.18, 0.05, uSunDir.y);
	if (uHasAir > 0.5) {
		float dh = max(uEye, 1.0);
		float mean_rho = uScaleH * (1.0 - exp(-dh / uScaleH)) / dh;
		float fog = 1.0 - exp(-uDensity * dist * mean_rho);
		ALBEDO *= 1.0 - fog;
		EMISSION = EMISSION * (1.0 - fog) + uHaze * (0.35 + 0.75 * max(sn.y, 0.0)) * fog * smoothstep(-0.12, 0.08, uSunDir.y);
	}
}

void light() {
	float vis = dot(LIGHT, vSunView) > 0.9999 ? vSunVis : 1.0;
	if (vis > 0.0) {
		float nl = max(dot(NORMAL, LIGHT), 0.0);
		float nv = max(dot(NORMAL, VIEW), 1e-3);
		float f;
		if (uAirless > 0.5) {
			float cg = clamp(dot(LIGHT, VIEW), -1.0, 1.0);
			float tan_half = sqrt(max((1.0 - cg) / max(1.0 + cg, 1e-6), 0.0));
			const float INV_SURGE_30 = 1.0 / (1.0 + 1.8 / (1.0 + 0.26794919 / 0.071));
			f = 2.0 / (nl + nv + 1e-4) * (1.0 + 1.8 / (1.0 + tan_half * (1.0 / 0.071))) * INV_SURGE_30;
		} else {
			const float S2 = 0.55 * 0.55;
			const float A = 1.0 - 0.5 * S2 / (S2 + 0.33);
			const float B_OVER_A = (0.45 * S2 / (S2 + 0.09)) / A;
			vec3 lp = normalize(LIGHT - NORMAL * nl + vec3(1e-5));
			vec3 vp = normalize(VIEW - NORMAL * nv + vec3(1e-5));
			float cphi = max(dot(lp, vp), 0.0);
			float s_term = sqrt(max((1.0 - nl * nl) * (1.0 - nv * nv), 0.0)) / max(nl, nv);
			f = 1.0 + B_OVER_A * cphi * s_term;
		}
		// Subtle diffuse ground-to-rock bounce onto the shaded flanks of boulders.
		float ground_bounce = (1.0 - smoothstep(0.0, 0.35, nl)) * (uAirless > 0.5 ? 0.09 : 0.14);
		DIFFUSE_LIGHT += (nl * f + ground_bounce) * vAO * vis * ATTENUATION * LIGHT_COLOR / PI;
	}
}
