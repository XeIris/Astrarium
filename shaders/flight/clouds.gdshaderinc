// THE CLOUD FIELD, shared by the cloud pass, the ground (shadows) and the sun
// (occlusion). Density only. Built as Nubis (Schneider) and Frostbite (Hillaire) do:
//   coverage  low-frequency: how much of the sky is cloud here
//   profile   a flat base (the lifting condensation level) and a rounded top
//   shape     Perlin warped by inverted Worley (cauliflower, not smoke); cloud where
//             shape × profile beats (1 − coverage)
//   erosion   high-frequency Worley off the edges only
// Samples are planet-fixed (uLocalToPlanet), measured from the planet's centre, so
// clouds don't ride with the vehicle (6.4e6 m in float32 is half a metre). Altitude
// is |p| − R, so the layer curves over the horizon. sim/flight/cloudfield.gd must
// match this sample for sample. Rendering: docs/physics/clouds.md.

#ifndef CLOUD_COMPUTE
#include "res://shaders/common/cloud_climate.gdshaderinc"

uniform sampler3D uCloudShape : filter_linear_mipmap, repeat_enable;    // Perlin fbm
uniform sampler3D uCloudWorley : filter_linear_mipmap, repeat_enable;   // inverted Worley, large cells
uniform sampler3D uCloudDetail : filter_linear_mipmap, repeat_enable;   // inverted Worley fbm, small
uniform float uCloudCoverage = 0.0;       // global fraction under opaque cloud; 0 = none
uniform float uCloudZ = 0.0;              // Terrain.cloud_global_z(uCloudCoverage)
uniform float uCloudItcz = 0.0;           // the ITCZ's latitude, rad
uniform float uCloudBase = 1500.0;        // m above the datum
uniform float uCloudTop = 4200.0;
uniform float uCloudSigma = 0.045;        // extinction at full density, 1/m
uniform mat3 uLocalToPlanet;              // local frame → planet-fixed rotating frame
uniform float uPlanetR = 6.371e6;         // radius of the altitude datum, m
uniform vec3 uCloudWind = vec3(0.0);      // planet-fixed displacement of the air, m
uniform vec3 uClearAt = vec3(0.0);        // planet-fixed: the launch site
uniform float uClearR = 0.0;              // how far round it the sky is thinned, m
#endif

// A fixed 40° turn about (1, 1, 1): the turret noise is sampled in a frame
// rotated against the weather's, so their tile boundaries never coincide.
const mat3 CLOUD_TURN = mat3(vec3(0.843228, 0.450325, -0.293553), vec3(-0.293553, 0.843228, 0.450325), vec3(0.450325, -0.293553, 0.843228));

// Everything below takes a point in the LOCAL frame (metres, y up, origin on
// the datum under the vehicle) and works in the planet-fixed frame from there.
vec3 cloud_planet(vec3 local) {
	return uLocalToPlanet * vec3(local.x, local.y + uPlanetR, local.z);
}

float cloud_remap(float v, float lo, float hi, float a, float b) {
	return a + (v - lo) * (b - a) / max(hi - lo, 1e-5);
}

// The layer's height fraction, 0 at the base and 1 at the top.
float cloud_hfrac(float radius) {
	return (radius - uPlanetR - uCloudBase) / (uCloudTop - uCloudBase);
}

// Precomputed log2(texels / tile) offsets so each sample calls log2(fp) once instead of five times.
const float CLOUD_LOD_WEATHER  = -8.73837379;
const float CLOUD_LOD_SYNOPTIC = -12.09506730;
const float CLOUD_LOD_SHAPE    = -6.01309000;
const float CLOUD_LOD_WORLEY   = -6.75238065;
const float CLOUD_LOD_DETAIL   = -4.09451760;

// Mip level from the pixel footprint `fp` (m) against the texel, since march samples
// have no useful screen derivatives. Otherwise the 17 m erosion glitters at range.
float cloud_lod(float fp, float tile, float texels) {
	return max(log2(fp * texels / tile), 0.0);
}

// Climatology probit offset b at planet-fixed point pp with |pp| = radius.
float cloud_b_at(vec3 pp, float radius) {
	// Planet-fixed north is −Y.
	float phi = asin(clamp(-pp.y / radius, -1.0, 1.0));
	return 0.245 + 0.246 * (uCloudZ + cloud_zonal_z(phi, uCloudItcz));
}

// Launch-site clearing multiplier (Apollo 12 commit criteria).
float cloud_clear_mult(vec3 pp) {
	if (uClearR <= 0.0) return 1.0;
	vec3 dc = pp - uClearAt;
	float d2 = dot(dc, dc);
	float r_hi = uClearR * 1.4;
	if (d2 >= r_hi * r_hi) return 1.0;
	return mix(0.2, 1.0, smoothstep(uClearR * 0.35, r_hi, sqrt(d2)));
}

// COVERAGE at a planet-fixed point using precomputed q = pp + uCloudWind, lfp = log2(fp),
// and climatology offset b.
float cloud_coverage_b(vec3 pp, vec3 q, float b, float lfp) {
	// Synoptic systems first (weight ±0.65, coarse tile): if synoptic alone pins cov to 0 or 1,
	// skip the 40 km weather fetch completely (exact).
	float synoptic = textureLod(uCloudShape, q * (1.0 / 420000.0) + vec3(0.71, 0.43, 0.05),
		max(lfp + CLOUD_LOD_SYNOPTIC, 0.0)).r;
	float base_cov = b + (synoptic - 0.5) * 1.3;
	if (base_cov <= -0.45) return 0.0;
	float cov;
	if (base_cov >= 1.45) {
		cov = 1.0;
	} else {
		float weather = textureLod(uCloudShape, q * (1.0 / 41000.0) + vec3(0.31, 0.17, 0.83),
			max(lfp + CLOUD_LOD_WEATHER, 0.0)).r;
		cov = clamp(base_cov + (weather - 0.5) * 0.9, 0.0, 1.0);
	}
	return cov * cloud_clear_mult(pp);
}

// COVERAGE at a planet-fixed point using precomputed q = pp + uCloudWind and lfp = log2(fp).
float cloud_coverage_lfp(vec3 pp, vec3 q, float radius, float lfp) {
	return cloud_coverage_b(pp, q, cloud_b_at(pp, radius), lfp);
}

// COVERAGE at a planet-fixed point (climatology, weather and synoptic systems,
// thinned over the pad). Split out because it varies over tens of km, so a march
// from above can reuse it (uCovReuse).
float cloud_coverage(vec3 pp, float radius, float fp) {
	float lfp = fp > 0.0 ? log2(fp) : -40.0;
	return cloud_coverage_lfp(pp, pp + uCloudWind, radius, lfp);
}

// Density (extinction, 1/m) given coverage, precomputed q = pp + uCloudWind,
// pre-rotated s = CLOUD_TURN * q / 6200, and lfp = log2(fp).
float cloud_density_cov_s(vec3 q, vec3 s, float hf, float detail, float fp, float lfp, float cov) {
	// PROFILE: flat base in the first 6%, a top rounding off over the upper half; squat
	// where the weather is thin, towering where it isn't.
	float top = mix(0.45, 1.0, clamp(cov * 1.3 - 0.1, 0.0, 1.0));
	float profile = smoothstep(0.0, 0.06, hf) * (1.0 - smoothstep(top * 0.55, top, hf));
	float one_m_cov = 1.0 - cov;
	// The normalized shape can only lower the profile before the coverage threshold.
	if (profile <= one_m_cov) return 0.0;
	// SHAPE: Perlin lifted by big inverted-Worley cells into turrets, turned against the
	// weather grid so the tilings don't align.
	float perlin = textureLod(uCloudShape, s, max(lfp + CLOUD_LOD_SHAPE, 0.0)).r;
	// Exact upper bound over worley ∈ [0, 1]: shape <= (perlin + 0.9) / 1.9, so reject before
	// sampling uCloudWorley whenever even worley = 0 cannot clear the coverage threshold.
	if ((perlin + 0.9) * profile <= 1.9 * one_m_cov) return 0.0;
	float worley = textureLod(uCloudWorley, s * 0.9 + vec3(0.5, 0.2, 0.7), max(lfp + CLOUD_LOD_WORLEY, 0.0)).r;
	float w = (1.0 - worley) * 0.9;
	float shape = (perlin + w) / (1.0 + w);
	float d = (shape * profile - one_m_cov) / max(cov, 1e-5);
	if (d <= 0.0) return 0.0;
	// EROSION, stronger toward the base and only where the cloud is thin; faded with
	// range and not fetched once faded.
	if (detail > 0.0 && fp < 40.0) {
		float k = detail * (1.0 - smoothstep(8.0, 40.0, fp));
		if (k > 0.0) {
			float e = textureLod(uCloudDetail, q * (1.0 / 820.0), max(lfp + CLOUD_LOD_DETAIL, 0.0)).r;
			e = mix(e, 1.0 - e, clamp(hf * 4.0, 0.0, 1.0));
			float elo = e * 0.42 * k;
			d = (d - elo) / max(1.0 - elo, 1e-5);
			if (d <= 0.0) return 0.0;
		}
	}
	// density ramps up over the lower third, so bases are not a hard sheet
	return d * smoothstep(0.0, 0.3, hf + 0.1) * uCloudSigma;
}

// Density (extinction, 1/m) given the coverage. `detail` (0..1) weights the
// erosion; `fp` is the footprint in metres, for the mip level.
float cloud_density_cov(vec3 pp, float hf, float detail, float fp, float cov) {
	vec3 q = pp + uCloudWind;
	float lfp = fp > 0.0 ? log2(fp) : -40.0;
	return cloud_density_cov_s(q, CLOUD_TURN * q * (1.0 / 6200.0), hf, detail, fp, lfp, cov);
}

float cloud_density_fp(vec3 pp, float detail, float fp) {
	float radius = length(pp);
	float hf = cloud_hfrac(radius);
	if (hf <= 0.0 || hf >= 1.0 || uCloudCoverage <= 0.0) return 0.0;
	vec3 q = pp + uCloudWind;
	float lfp = fp > 0.0 ? log2(fp) : -40.0;
	float cov = cloud_coverage_lfp(pp, q, radius, lfp);
	if (cov <= 0.0) return 0.0;
	return cloud_density_cov_s(q, CLOUD_TURN * q * (1.0 / 6200.0), hf, detail, fp, lfp, cov);
}

float cloud_density_pp(vec3 pp, bool detail) {
	return cloud_density_fp(pp, detail ? 1.0 : 0.0, 0.0);
}

float cloud_density(vec3 local, bool detail) {
	return cloud_density_pp(cloud_planet(local), detail);
}

// Ray-hoisted optical depth from planet-frame (pp0, q0, s0) along (dir_p, s_dir), avoiding
// per-step mat3 transforms, reusing caller coverage within cov_reach metres (weather texels
// are 427 m; synoptic texels are 4375 m), and exiting early once the sun ray leaves the shell.
float cloud_optical_depth_ray_ex(vec3 pp0, vec3 q0, vec3 s0, vec3 dir_p, vec3 s_dir,
		int n, float first, float fp, float lfp, float cov, float cov_reach, float b_hint) {
	if (uCloudCoverage <= 0.0) return 0.0;
	float inv_thick = 1.0 / (uCloudTop - uCloudBase);
	float base_r = uPlanetR + uCloudBase;
	float od = 0.0;
	float t = 0.0;
	float ds = first;
	for (int i = 0; i < n; i++) {
		t += ds * 0.5;
		vec3 pp = pp0 + dir_p * t;
		float radius = length(pp);
		float hf = (radius - base_r) * inv_thick;
		if (hf > 0.0 && hf < 1.0) {
			vec3 q = q0 + dir_p * t;
			float local_cov;
			if (cov >= 0.0 && t < cov_reach) {
				local_cov = cov;
			} else if (b_hint > -1e5) {
				local_cov = cloud_coverage_b(pp, q, b_hint, lfp);
			} else {
				local_cov = cloud_coverage_lfp(pp, q, radius, lfp);
			}
			if (local_cov > 0.0)
				od += cloud_density_cov_s(q, s0 + s_dir * t, hf, 0.0, fp, lfp, local_cov) * ds;
		} else if (hf >= 1.0 && dot(pp, dir_p) > 0.0) {
			break;
		} else if (hf <= 0.0 && dot(pp, dir_p) <= 0.0) {
			break;
		}
		t += ds * 0.5;
		ds *= 2.0;
	}
	return od;
}

float cloud_optical_depth_ray(vec3 pp0, vec3 q0, vec3 s0, vec3 dir_p, vec3 s_dir,
		int n, float first, float fp, float lfp, float cov) {
	return cloud_optical_depth_ray_ex(pp0, q0, s0, dir_p, s_dir, n, first, fp, lfp,
		cov, cov >= 0.0 ? 1e9 : 0.0, -1e6);
}

// Optical depth from a local point toward `dir`: `n` geometric samples from `first`
// metres. `fp` is the pixel's footprint. `cov` < 0 reads coverage per sample,
// otherwise it is used throughout.
float cloud_optical_depth_fp(vec3 local, vec3 dir, int n, float first, float fp, float cov) {
	if (uCloudCoverage <= 0.0) return 0.0;
	vec3 pp0 = cloud_planet(local);
	vec3 dir_p = uLocalToPlanet * dir;
	vec3 q0 = pp0 + uCloudWind;
	float lfp = fp > 0.0 ? log2(fp) : -40.0;
	return cloud_optical_depth_ray(pp0, q0, CLOUD_TURN * q0 * (1.0 / 6200.0),
		dir_p, CLOUD_TURN * dir_p * (1.0 / 6200.0), n, first, fp, lfp, cov);
}

float cloud_optical_depth(vec3 local, vec3 dir, int n, float first) {
	return cloud_optical_depth_fp(local, dir, n, first, 0.0, -1.0);
}

// Sphere crossings given precomputed offset length lc = |c| and projection b = dot(c, rd).
vec2 cloud_sphere_cb(float lc, float b, float h) {
	float r = uPlanetR + h;
	// |c|² − r² as (|c| − r)(|c| + r): the difference is small, the sum is not
	float cc = (lc - r) * (lc + r);
	float disc = b * b - cc;
	if (disc < 0.0) return vec2(-1.0);
	float s = sqrt(disc);
	return vec2(-b - s, -b + s);
}

// The ray's crossings of the sphere of radius uPlanetR + h, computed about the
// camera's offset so the big numbers cancel first.
vec2 cloud_sphere(vec3 ro, vec3 rd, float h) {
	vec3 c = vec3(ro.x, ro.y + uPlanetR, ro.z);
	return cloud_sphere_cb(length(c), dot(c, rd), h);
}
