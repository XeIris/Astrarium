// THE CLOUD PASS: a raymarched cumulus layer for local space, from below, inside or
// above, stopping at the depth buffer. Beer–Lambert with Hillaire's integration, a
// two-lobe Henyey–Greenstein sun, an extra scattering octave plus two-stream
// diffusion (1/(1 + ¾τ(1 − g))), sky and ground light, and aerial perspective.
// Steps grow geometrically with range, jittered in s. Output is premultiplied
// (alpha = coverage). Derivation and sampling: docs/physics/clouds.md.
#ifndef CLOUD_COMPUTE
uniform vec3 uCamLocal = vec3(0.0);       // camera position in the local frame, m
uniform vec3 uSunDir = vec3(0.0, 1.0, 0.0);
// Light at full day, before the local sun height: each sample takes its own (see
// cloud_daylight), since from orbit the march spans the terminator.
uniform vec3 uSunColor = vec3(1.0);       // irradiance at the layer, HDR, already reddened
uniform vec3 uSkyTop = vec3(0.3, 0.4, 0.6);   // skylight on a cloud's upper faces
uniform vec3 uSkyNight = vec3(0.005);         // the night sky's floor
uniform vec3 uSkyBottom = vec3(0.02);         // skylight from below
uniform vec3 uBounce = vec3(0.1);             // ground bounce per unit sun height
uniform vec3 uHaze = vec3(0.56, 0.71, 0.91);
uniform float uHazeDensity = 2.6e-5;      // the ground's aerial-perspective coefficient
uniform float uHazeRho = 1.0;             // air density at the camera, relative
uniform float uMaxDist = 120000.0;        // how far the march may run, m
uniform int uSteps = 56;
uniform int uLightSteps = 6;
uniform float uDetail = 1.0;
uniform float uPixAngle = 0.0009;        // radians per pixel, for the mip level
// Upper-atmosphere LOD, set per frame by localview.gd: fewer steps, a stretched
// first light step, coverage re-read every uCovReuse m (0 = every sample).
uniform float uLightFirst = 45.0;
uniform float uCovReuse = 0.0;
#endif

float hg(float c, float g) {
	float g2 = g * g;
	float d = max(1.0 + g2 - 2.0 * g * c, 1e-4);
	return (1.0 - g2) / (12.566371 * d * sqrt(d));
}

// The sun's height over the local horizon at a planet-frame point (uLocalToPlanet is orthonormal).
vec3 cloud_daylight_pp(vec3 pp, float radius, vec3 sun_p, float inv_planet_r) {
	float mu = dot(pp, sun_p) / radius;
	float h = max(radius - uPlanetR, 0.0);
	float dip = sqrt(2.0 * h * inv_planet_r);
	return vec3(smoothstep(-dip - 0.015, -dip + 0.03, mu), clamp(mu * 2.0 + 0.25, 0.0, 1.0), mu);
}

// The sun's height over the local horizon at a local-frame point, and how much of it
// and of the sky reach there: x the direct sun, cut by the planet's shadow (the sun is
// up to √(2h/R) below the horizon at height h); y the twilight sky, as the dome's.
vec3 cloud_daylight(vec3 p) {
	vec3 from_center = vec3(p.x, p.y + uPlanetR, p.z);
	float radius = length(from_center);
	float mu = dot(from_center / radius, uSunDir);
	float h = max(radius - uPlanetR, 0.0);
	float dip = sqrt(2.0 * h / uPlanetR);
	return vec3(smoothstep(-dip - 0.015, -dip + 0.03, mu), clamp(mu * 2.0 + 0.25, 0.0, 1.0), mu);
}

// Interleaved gradient noise (Jimenez 2014): a per-pixel offset with no
// low-frequency structure, so a jittered march shows grain, not bands.
float ign(vec2 p) {
	return fract(52.9829189 * fract(dot(p, vec2(0.06711056, 0.00583715))));
}

// Sub-step length a segment containing cloud is refined to, and the most
// sub-steps one segment may take (see the march).
const float REFINE_LEN = 150.0;
const int REFINE_MAX = 6;

// Second-order binomial height above base_r along ray (|ro_p|² - base_r² = c_base, 2·ro_p·rd_p = two_b).
// Accurate to < 1 mm across a cloud layer without sqrt().
float cloud_dh_fast(float t, float c_base, float two_b, float inv_2base) {
	float x = (c_base + t * (two_b + t)) * inv_2base;
	return x - x * x * inv_2base;
}

// Density at distance t along planet-frame ray ro_p + rd_p * t.
// Uses precomputed climatology b(t), 600 m synoptic / 150 m weather caching, and exact prof_hi reject.
float probe_ray(vec3 ro_p, vec3 rd_p, float t, float base_r, float inv_thick,
		float c_base, float two_b, float inv_2base, float t0, float b0, float b_slope,
		bool no_mip, float wea_reuse, inout float t_syn, inout float syn_val,
		inout float t_wea, inout float wea_val, out float cov) {
	float dh = cloud_dh_fast(t, c_base, two_b, inv_2base);
	float hf = dh * inv_thick;
	cov = 0.0;
	if (hf <= 0.0 || hf >= 1.0) return 0.0;
	vec3 pp = ro_p + rd_p * t;
	float fp = no_mip ? 0.0 : t * uPixAngle;
	float lfp = no_mip ? -40.0 : (fp > 0.0 ? log2(fp) : -40.0);
	vec3 q = pp + uCloudWind;
	float b = b_slope > -1e5 ? (b0 + b_slope * (t - t0)) : cloud_b_at(pp, base_r + dh);
	if (t - t_syn >= 600.0) {
		syn_val = textureLod(uCloudShape, q * (1.0 / 420000.0) + vec3(0.71, 0.43, 0.05),
			max(lfp + CLOUD_LOD_SYNOPTIC, 0.0)).r;
		t_syn = t;
	}
	float base_cov = b + (syn_val - 0.5) * 1.3;
	if (base_cov <= -0.45) return 0.0;
	float clear_m = uClearR > 0.0 ? cloud_clear_mult(pp) : 1.0;
	// Exact upper bound over weather ∈ [0, 1]: reject before weather/shape when even weather = 1
	// cannot clear the vertical profile at hf.
	float cov_hi = min(base_cov + 0.45, 1.0) * clear_m;
	float top_hi = mix(0.45, 1.0, clamp(cov_hi * 1.3 - 0.1, 0.0, 1.0));
	float prof_hi = smoothstep(0.0, 0.06, hf) * (1.0 - smoothstep(top_hi * 0.55, top_hi, hf));
	if (prof_hi <= 1.0 - cov_hi) {
		cov = -1.0;
		return 0.0;
	}
	if (base_cov >= 1.45) {
		cov = clear_m;
	} else {
		if (t - t_wea >= wea_reuse) {
			wea_val = textureLod(uCloudShape, q * (1.0 / 41000.0) + vec3(0.31, 0.17, 0.83),
				max(lfp + CLOUD_LOD_WEATHER, 0.0)).r;
			t_wea = t;
		}
		cov = clamp(base_cov + (wea_val - 0.5) * 0.9, 0.0, 1.0) * clear_m;
	}
	if (cov <= 0.0) return 0.0;
	return cloud_density_cov_s(q, CLOUD_TURN * q * (1.0 / 6200.0), hf, uDetail, fp, lfp, cov);
}

float cloud_jitter(ivec2 pixel) {
	uint hh = uint(pixel.x) * 1973u + uint(pixel.y) * 9277u + 26699u;
	hh = (hh ^ (hh >> 16u)) * 2246822519u;
	hh = (hh ^ (hh >> 13u)) * 3266489917u;
	hh ^= hh >> 16u;
	return float(hh >> 8u) * (1.0 / 16777216.0);
}

vec2 cloud_interval(vec3 ro, vec3 rd) {
	// The shell between the base and top spheres, from wherever the camera is.
	vec3 c = vec3(ro.x, ro.y + uPlanetR, ro.z);
	float lc = length(c);
	float b = dot(c, rd);
	float h = lc - uPlanetR;
	vec2 tb = cloud_sphere_cb(lc, b, uCloudBase);
	vec2 tt = cloud_sphere_cb(lc, b, uCloudTop);
	float t0;
	float t1;
	if (h < uCloudBase) {
		// below: out through the base (the far root), then out through the top
		if (tb.y <= 0.0) return vec2(0.0);
		t0 = max(tb.y, 0.0);
		t1 = tt.y;
	} else if (h > uCloudTop) {
		// above: in through the top; out through the base if the ray reaches
		// it, else back out through the top on the far side of the dip
		if (tt.x <= 0.0) return vec2(0.0);
		t0 = tt.x;
		t1 = tb.x > 0.0 ? tb.x : tt.y;
	} else {
		// inside: until the first of the two surfaces it meets
		t0 = 0.0;
		t1 = tb.x > 0.0 ? tb.x : tt.y;
	}
	return vec2(t0, t1);
}

vec4 cloud_march(vec3 ro, vec3 rd, float t0, float t1, float jitter) {
	// Keep shading invariants (phase lobes, sun_p, s_sun) inside `if (K > 0)` so clear-sky
	// probe loops stay below Apple9's register-occupancy cliff.
	vec3 ro_p = cloud_planet(ro);
	vec3 rd_p = uLocalToPlanet * rd;
	float base_r = uPlanetR + uCloudBase;
	float inv_thick = 1.0 / (uCloudTop - uCloudBase);
	float lc = length(ro_p);
	float two_b = 2.0 * dot(ro_p, rd_p);
	float c_base = (lc - base_r) * (lc + base_r);
	float inv_2base = 0.5 / base_r;
	// Climatology b(phi) varies over >500 km; linear interpolation over <= 200 km stays within 3e-4.
	float b0 = 0.0;
	float b_slope = -1e6;
	if ((t1 - t0) <= 200000.0) {
		vec3 p0 = ro_p + rd_p * t0;
		vec3 p1 = ro_p + rd_p * t1;
		b0 = cloud_b_at(p0, length(p0));
		b_slope = (cloud_b_at(p1, length(p1)) - b0) / max(t1 - t0, 1.0);
	}
	bool no_mip = uDetail <= 0.0 && t1 * uPixAngle <= 64.0;
	float wea_reuse = max(uCovReuse, 150.0);

	vec3 col = vec3(0.0);
	float T = 1.0;
	float tw = 0.0;       // transmittance-weighted distance, for the haze
	float wsum = 0.0;
	vec3 lw = vec3(0.0);  // transmittance-weighted daylight, for the haze
	// Steps uniform in s, t(s) = t0 + base·(rˢ − 1), floored near the camera and sized
	// to reach t1. The jitter is on s, or every pixel samples the same shells and the
	// deck reads as sheets. Grazing rays get more steps (no step over ~15% of its range,
	// up to 2× budget). Segments whose probe or a neighbour's finds cloud are refined
	// into ~REFINE_LEN sub-steps (up to REFINE_MAX).
	float base = max(t0, 30.0);
	float span = max((t1 - t0 + base) / base, 1.001);
	int N = clamp(int(ceil(log(span) / log(1.15))), uSteps, uSteps * 2);
	float lr = log(span) / float(N);
	float er_step = exp(lr);
	float er = exp(lr * jitter);
	float ta = t0;
	float te = min(t0 + base * (er - 1.0), t1);
	float t_syn = -1e9; float syn_val = 0.5;
	float t_wea = -1e9; float wea_val = 0.5;
	float c_cur; float c_nxt = 0.0;
	float p_prv = 0.0;
	float p_cur = probe_ray(ro_p, rd_p, 0.5 * (ta + te), base_r, inv_thick, c_base, two_b, inv_2base,
		t0, b0, b_slope, no_mip, wea_reuse, t_syn, syn_val, t_wea, wea_val, c_cur);
	for (int i = 0; i < 160; i++) {
		if (i > N || ta >= t1) break;
		// segment i runs from the last boundary to s = i + jitter (the first
		// and last are partial)
		float step = te - ta;
		er *= er_step;
		float tn = i < N ? min(t0 + base * (er - 1.0), t1) : t1;
		float p_nxt = i < N ? probe_ray(ro_p, rd_p, 0.5 * (te + tn), base_r, inv_thick, c_base, two_b, inv_2base,
			t0, b0, b_slope, no_mip, wea_reuse, t_syn, syn_val, t_wea, wea_val, c_nxt) : 0.0;
		bool busy = max(p_prv, max(p_cur, p_nxt)) > 0.0;
		int K = busy ? clamp(int(ceil(step / REFINE_LEN)), 1, REFINE_MAX) : 0;
		if (K == 1 && p_cur <= 0.0) K = 0;
		if (K > 0) {
			float sub = step / float(K);
			float cov = c_cur;
			if (K > 1 && cov < 0.0) {
				float tm = 0.5 * (ta + te);
				vec3 ppm = ro_p + rd_p * tm;
				float fpm = no_mip ? 0.0 : tm * uPixAngle;
				float lfpm = no_mip ? -40.0 : (fpm > 0.0 ? log2(fpm) : -40.0);
				float bm = b_slope > -1e5 ? (b0 + b_slope * (tm - t0)) : cloud_b_at(ppm, length(ppm));
				cov = cloud_coverage_b(ppm, ppm + uCloudWind, bm, lfpm);
			}
			float cosT = dot(rd, uSunDir);
			float ph0 = mix(hg(cosT, 0.80), hg(cosT, -0.25), 0.25);
			float ph1 = mix(hg(cosT, 0.40), hg(cosT, -0.12), 0.25);
			float powder_mix = 0.5 * (1.0 - clamp(cosT, 0.0, 1.0));
			vec3 sun_p = uLocalToPlanet * uSunDir;
			vec3 s_sun = CLOUD_TURN * sun_p * (1.0 / 6200.0);
			float inv_planet_r = 1.0 / uPlanetR;
			float light_cov_reach = uCovReuse > 0.0 ? 1e9 : 300.0;
			float od = -1.0;
			float sun_scat = 0.0;
			for (int k = 0; k < REFINE_MAX; k++) {
				if (k >= K) break;
				float ts = ta + (float(k) + 0.5) * sub;
				float dh = cloud_dh_fast(ts, c_base, two_b, inv_2base);
				float hf = dh * inv_thick;
				if (hf <= 0.0 || hf >= 1.0) continue;
				vec3 pp = ro_p + rd_p * ts;
				float fp = no_mip ? 0.0 : ts * uPixAngle;
				float lfp = no_mip ? -40.0 : (fp > 0.0 ? log2(fp) : -40.0);
				vec3 q = pp + uCloudWind;
				vec3 s = CLOUD_TURN * q * (1.0 / 6200.0);
				float sigma;
				if (K == 1) sigma = p_cur;   // the probe IS this sample
				else {
					// the coverage varies over tens of km: a refined segment's
					// sub-steps share the probe's
					sigma = cov > 0.0 ? cloud_density_cov_s(q, s, hf, uDetail, fp, lfp, cov) : 0.0;
				}
				if (sigma <= 0.0) continue;
				// light: optical depth toward the sun, single scattering, one octave and the
				// diffusion floor. Once per segment, shared by its sub-steps.
				if (od < 0.0) {
					float b_here = b_slope > -1e5 ? (b0 + b_slope * (ts - t0)) : -1e6;
					od = cloud_optical_depth_ray_ex(pp, q, s, sun_p, s_sun, uLightSteps, uLightFirst,
						fp, lfp, cov, light_cov_reach, b_here);
					float eh = exp(-0.5 * od);
					sun_scat = ph0 * (eh * eh) + 0.5 * ph1 * eh + 0.10 / (1.0 + 0.11 * od);
				}
				vec3 dl = cloud_daylight_pp(pp, base_r + dh, sun_p, inv_planet_r);
				vec3 sun = uSunColor * (dl.x * sun_scat);
				// Powder: a cloud's near edge is darker than its interior. Soft, away from the
				// forward lobe.
				float powder = mix(1.0, 1.0 - exp(-sigma * 90.0), powder_mix);
				vec3 amb = mix(uSkyBottom * dl.y + uBounce * max(dl.z, 0.0) * dl.x, uSkyTop * dl.y,
					smoothstep(0.0, 1.0, hf)) + uSkyNight;
				float Ts = exp(-sigma * sub);
				float dT = T * (1.0 - Ts);
				col += dT * (sun * (powder * 3.14159265) + amb);
				tw += dT * ts;
				wsum += dT;
				lw += dT * dl;
				T *= Ts;
				if (T < 0.01) break;
			}
		}
		if (T < 0.01) break;
		ta = te; te = tn;
		p_prv = p_cur; p_cur = p_nxt; c_cur = c_nxt;
	}
	float a = 1.0 - T;
	if (a <= 0.002) return vec4(0.0);
	// aerial perspective at the distance the cloud actually is
	float inv_wsum = 1.0 / max(wsum, 1e-5);
	float dist = tw * inv_wsum;
	float fog = 1.0 - exp(-uHazeRho * uHazeDensity * dist);
	vec3 dw = lw * inv_wsum;
	col = mix(col, uHaze * (0.35 + 0.75 * max(dw.z, 0.0)) * dw.y * a, clamp(fog, 0.0, 1.0));
	return vec4(col, a);
}
