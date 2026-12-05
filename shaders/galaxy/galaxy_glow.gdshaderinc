// The glow's body (galaxy_glow.gdshader). Compiled with LOCAL_DUST for the Milky Way, whose
// glow draws the measured dust's shells around the Sun (galaxy_glow_local.gdshader); without it
// the shells' branches fold away. The grid's lookup (gal_ld3) is in every galaxy's glow and stars
// and returns at once where uLD3P.w is 0.
#include "res://shaders/common/temp_pass.gdshaderinc"
#include "res://shaders/galaxy/gal_model.gdshaderinc"

uniform vec3 uCamLocal = vec3(0.0, 0.0, 60.0);
uniform vec3 uBox = vec3(30.0, 4.0, 30.0);
uniform float uSphereR = 8.0;
uniform float uSphereCore = 0.5;
uniform float uRes = 0.0;
// Share of each population's light in stars too faint to resolve: (disc, spheroid).
uniform vec2 uFaint = vec2(1.0);
// Pixel value per L☉ kpc⁻² sr⁻¹ (the sky's star calibration, sim/galaxy/gal_visual.gd).
uniform float uGain = 1.0;
// One pixel's angle (rad): the interstellar medium's finest drawn octave.
uniform float uPix = 1e-3;
uniform vec3 uDiscCol = vec3(1.0);
uniform vec3 uSphereCol = vec3(1.0);
uniform vec3 uYoungCol = vec3(1.0);
// Extinction in the red, green and blue channels relative to V.
uniform vec3 uExt = vec3(0.748, 1.0, 1.324);
// galaxylookcheck only: no light nearer than this.
uniform float uInner = 0.0;
// The real far stars' light seen from the Sun (sim/galaxy/gal_neighbourhood.gd), given up
// by the glow: radiance on galactic (l, b), the Sun's axes, and pixel value per radiance
// times the set's weight (0: none).
// Read by hand (cat_map): wrapped in longitude, clamped in latitude, so a pole never
// borrows the other pole's light as a wrapping sampler would.
uniform sampler2D uCatMap : filter_nearest, repeat_disable;

vec3 cat_map(vec2 uv) {
	ivec2 size = textureSize(uCatMap, 0);
	vec2 p = uv * vec2(size) - 0.5;
	vec2 f = p - floor(p);
	int x0 = int(floor(p.x));
	x0 = ((x0 % size.x) + size.x) % size.x;
	int x1 = (x0 + 1) % size.x;
	int y0 = clamp(int(floor(p.y)), 0, size.y - 1);
	int y1 = clamp(int(floor(p.y)) + 1, 0, size.y - 1);
	vec3 a = mix(texelFetch(uCatMap, ivec2(x0, y0), 0).rgb, texelFetch(uCatMap, ivec2(x1, y0), 0).rgb, f.x);
	vec3 b = mix(texelFetch(uCatMap, ivec2(x0, y1), 0).rgb, texelFetch(uCatMap, ivec2(x1, y1), 0).rgb, f.x);
	return mix(a, b, f.y);
}
uniform mat3 uSunBasis = mat3(1.0);
uniform float uCatGain = 0.0;
// The thinnest dust layer's scale height (kpc); large where there is none thinner.
uniform float uThin = 1e9;

const int N_DISC = 32;
// The asinh scale (kpc) about the camera for rays from inside the disc's layer.
const float SC_INSIDE = 0.5;
const int N_SPHERE = 16;

vec2 box_hit(vec3 o, vec3 d, vec3 b) {
	vec3 inv = 1.0 / d;
	vec3 t1 = (-b - o) * inv;
	vec3 t2 = (b - o) * inv;
	vec3 lo = min(t1, t2);
	vec3 hi = max(t1, t2);
	return vec2(max(max(lo.x, lo.y), lo.z), min(min(hi.x, hi.y), hi.z));
}

vec2 sphere_hit(vec3 o, vec3 d, float r) {
	float b = dot(o, d);
	float c = dot(o, o) - r * r;
	float h = b * b - c;
	if (h < 0.0) return vec2(1.0, 0.0);
	h = sqrt(h);
	return vec2(-b - h, -b + h);
}

const int N_TAU = N_DISC + 1;
// Light through a step of optical depth kd (V-band), using precomputed invExt = 1/uExt
// so the step takes one scalar reciprocal instead of three per-channel divisions.
vec3 even_step_kd(float kd, vec3 invExt, inout vec3 trans) {
	vec3 kc = kd * uExt;
	vec3 t_next = trans * exp(-kc);
	vec3 inv_kc = invExt / max(kd, 1e-6);
	vec3 a = mix(trans * (vec3(1.0) - 0.5 * kc), (trans - t_next) * inv_kc, step(vec3(1e-4), kc));
	trans = t_next;
	return a;
}

// Disc and young light through the disc's layer with its dust, front to back, in legs:
// N_NEAR samples even in s up to uRes, where the drawn stars take over; with the measured dust
// around the Sun (gal_local_dust, drawn as seen from the Sun), one step per shell of it out to its
// edge; and the rest uniform in asinh about the plane crossing beyond. Fills the optical depth at
// each sample boundary (tv) and the legs' parameters (leg: t0, dn, tm, t1; arc: tc, sc, u0, du;
// sh: the asinh leg's start, the shell steps, the first shell) for the spheroid's march, which
// inverts them rather than storing boundaries.
const int N_NEAR = 4;
vec3 march_disc(vec3 o, vec3 d, float t0, float t1, float tc, float sc, float jit, float faint,
		vec2 ism, inout float tv[N_TAU], out vec4 leg, out vec4 arc, out vec3 sh) {
#ifdef LOCAL_DUST
	bool ld = uLDK > 0 && uLDFade > 0.0;
#else
	const bool ld = false;
#endif
	vec3 acc = vec3(0.0);
	float tau = 0.0;
	vec3 trans = vec3(1.0);
	float tm = clamp(uRes, t0, t1);
	float dn = (tm - t0) / float(N_NEAR);
	// The shells beyond the near leg, from ks; the asinh leg from the last one's edge.
	int ks = 0;
	int n_sh = 0;
	float tx = tm;
	vec2 uv = vec2(0.0);
	if (ld) {
		for (int k = 0; k < LD_MAX; k++) {
			if (k >= uLDK || uLDR[k] > tm) break;
			ks = k + 1;
		}
		n_sh = uLDK - ks;
		tx = clamp(uLDR[uLDK - 1], tm, t1);
		uv = gal_ld_uv(d);
	}
	float u0 = asinh((tx - tc) / sc);
	float u1 = asinh((t1 - tc) / sc);
	// The grid's read length at t: the step the asinh leg would take there over the whole chord,
	// whatever the near leg and the shells take, so the drawn dust does not move with them.
	float du_ref = (u1 - asinh((t0 - tc) / sc)) / float(N_DISC - N_NEAR);
	float du = (u1 - u0) / float(N_DISC - N_NEAR - n_sh);
	leg = vec4(t0, dn, tm, t1);
	arc = vec4(tc, sc, u0, du);
	sh = vec3(tx, float(n_sh), float(ks));
	// The measured dust in the near leg's shell, and the model's share there.
	float r0 = ld ? uLDFade * uLDW[0] * gal_ld_at(uv, 0) : 0.0;
	float w0 = ld ? uLDFade * uLDW[0] : 0.0;
	float ism_d = gal_ism_dust(ism.x);
	float ref_ratio = du > 0.0 ? du_ref / du : 0.0;
	vec3 invExt = 1.0 / uExt;
	// Step sinh/cosh multiplicatively across the asinh leg instead of calling both per step.
	float ea = exp(u0 + jit * du);
	float iea = 1.0 / ea;
	float ea_step = exp(du);
	float iea_step = 1.0 / ea_step;
	for (int i = 0; i < N_DISC; i++) {
		tv[i] = tau;
		bool near_leg = i < N_NEAR;
		bool in_shell = i >= N_NEAR && i < N_NEAR + n_sh;
		float t;
		float ds;
		float foot;
		// The measured dust's τ_V per kpc over the step and the model's share of its own.
		float rate = 0.0;
		float keep = 1.0;
		bool dust = true;
		if (in_shell) {
			// A shell of the measured dust, even along it, read at its middle without jitter: its
			// light, and its model dust where the map does not have it to itself.
			int k = ks + i - N_NEAR;
			float ta = min(max(tm, k > 0 ? uLDR[k - 1] : 0.0), t1);
			float te = min(uLDR[k], t1);
			ds = te - ta;
			float w = uLDFade * uLDW[k];
			rate = w * gal_ld_at(uv, k);
			keep = 1.0 - w;
			dust = w < 1.0;
			t = 0.5 * (ta + te);
			foot = ds;
		} else if (near_leg) {
			t = t0 + (float(i) + jit) * dn;
			ds = dn;
			// The near leg lies in the measured dust's first shell, where the map is even.
			rate = r0;
			keep = 1.0 - w0;
			dust = w0 < 1.0;
			foot = uLD3P.w > 0.0 ? sqrt(sc * sc + (t - tc) * (t - tc)) * du_ref : 0.0;
		} else {
			t = tc + sc * 0.5 * (ea - iea);
			ds = sc * 0.5 * (ea + iea) * du;
			foot = ds * ref_ratio;
			ea *= ea_step;
			iea *= iea_step;
		}
		// An empty leg (for example uRes = 0) leaves both light and depth alone.
		if (ds == 0.0) continue;
		float jd;
		float jy;
		float dk;
		float dg;
		float wg;
		gal_disc_sample(o + d * t, foot, jd, jy, dk, dg, wg, dust);
		// The shells' share is 1 − keep, the grid's wg; the model's dust has what they leave.
		float kk = max(keep - wg, 0.0) * dk * ism_d + dg + rate;
		float in_mask = step(uInner, t);
		float near = (t < uRes ? faint : 1.0) * in_mask;
		float kd = kk * ds;
		vec3 att = even_step_kd(kd, invExt, trans);
		acc += (jd * near * uDiscCol + jy * ism.y * in_mask * uYoungCol) * ds * att;
		tau += kd;
	}
	tv[N_DISC] = tau;
	return acc;
}

vec3 march_sphere(vec3 o, vec3 d, float t0, float t1, float tc, float sc, float jit, float faint,
		float tv[N_TAU], vec4 leg, vec4 arc, vec3 sh) {
	float u0 = asinh((t0 - tc) / sc);
	float u1 = asinh((t1 - tc) / sc);
	float du = (u1 - u0) / float(N_SPHERE);
	float tau_end = tv[N_DISC];
	vec3 att_end = tau_end > 0.0 ? exp(-tau_end * uExt) : vec3(1.0);
	// Transform the ray into the stretched bar frame once so each step evaluates r² as a scalar quadratic.
	float inv_bz = 1.0 / uBar.z;
	float inv_bw = 1.0 / uBar.w;
	vec3 ob = vec3(o.x * uBar.x + o.z * uBar.y, o.y * inv_bw, (-o.x * uBar.y + o.z * uBar.x) * inv_bz);
	vec3 db = vec3(d.x * uBar.x + d.z * uBar.y, d.y * inv_bw, (-d.x * uBar.y + d.z * uBar.x) * inv_bz);
	float ob2 = dot(ob, ob);
	float two_ob_db = 2.0 * dot(ob, db);
	float db2 = dot(db, db);
	float k_bar = inv_bz * inv_bw;
	float inv_dn = 1.0 / max(leg.y, 1e-9);
	float sh_scale = sh.y / max(sh.x - leg.z, 1e-9);
	float inv_sc = 1.0 / arc.y;
	float inv_du = 1.0 / max(arc.w, 1e-9);
	float e = exp(u0 + jit * du);
	float ie = 1.0 / e;
	float e_step = exp(du);
	float ie_step = 1.0 / e_step;
	vec3 acc = vec3(0.0);
	for (int i = 0; i < N_SPHERE; i++) {
		float t = tc + sc * 0.5 * (e - ie);
		float ch = 0.5 * (e + ie);
		e *= e_step;
		ie *= ie_step;
		vec3 att = vec3(1.0);
		if (tau_end > 0.0 && t > leg.x) {
			if (t >= leg.w) {
				att = att_end;
			} else {
				float x;
				if (t < leg.z) {
					x = (t - leg.x) * inv_dn;
				} else if (t < sh.x) {
					x = float(N_NEAR) + (t - leg.z) * sh_scale;
				} else {
					x = float(N_NEAR) + sh.y + (asinh((t - arc.x) * inv_sc) - arc.z) * inv_du;
				}
				x = clamp(x, 0.0, float(N_DISC) - 1e-3);
				int idx = int(x);
				att = exp(-mix(tv[idx], tv[idx + 1], x - float(idx)) * uExt);
			}
		}
		float r2 = max(ob2 + t * (two_ob_db + db2 * t), 1e-6);
		acc += gal_sphere_j_r2(r2, k_bar) * (sc * ch * (t < uRes ? faint : 1.0) * step(uInner, t)) * att;
	}
	return acc * du;
}

void fragment() {
	if (is_temp_pass(CAMERA_VISIBLE_LAYERS)) discard;
	// Camera-relative world direction, then galaxy-local (the model has no scale).
	vec3 dw = normalize((INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz);
	vec3 d = normalize(transpose(mat3(MODEL_MATRIX)) * dw);
	vec3 o = uCamLocal;
	// A per-pixel offset from an integer hash: structured noise (interleaved gradient)
	// reads as hatching across a thin dust lane, white noise as grain.
	uvec2 px = uvec2(FRAGCOORD.xy);
	uint hh = px.x * 1973u + px.y * 9277u + 26699u;
	hh = (hh ^ (hh >> 16u)) * 2246822519u;
	hh = (hh ^ (hh >> 13u)) * 3266489917u;
	hh ^= hh >> 16u;
	float jit = float(hh >> 8u) * (1.0 / 16777216.0);
	vec3 disc = vec3(0.0);
	float tv[N_TAU];
	for (int i = 0; i < N_TAU; i++) tv[i] = 0.0;
	// No disc crossing: tau_at reads zero everywhere.
	vec4 leg = vec4(1e30);
	vec4 arc = vec4(0.0, 1.0, 0.0, 1.0);
	vec3 sh = vec3(0.0);
	vec2 tbx = box_hit(o, d, uBox);
	tbx.x = max(tbx.x, 0.0);
	// A spheroid alone (NGC 5195, M87) has nothing in the disc's layer to march.
	bool disc_on = uDisc.x > 0.0 || uDiscMap.x > 0.0 || uYoung.x > 0.0 || uSpiral.x > 0.0
		|| uDust.x > 0.0 || uDustMap.x > 0.0 || uRing[0].z > 0.0;
	if (disc_on && tbx.y > tbx.x) {
		// Sampled on the thinner of the disc's light and its dust layer, so a 20 pc dust
		// lane is not stepped over.
		float sc = max(min(uDisc.z, uThin), 0.005) / max(abs(d.y), 1e-4);
		float tc = clamp(-o.y / (abs(d.y) > 1e-6 ? d.y : 1e-6), tbx.x, tbx.y);
		// The medium below the map, seen from outside its layer, where the ray crosses the
		// plane: a tilted thick layer does not smear it and the march adds no grain. Inside means
		// within the layer and inside the galaxy's box: a camera beside the box, however near the
		// plane, sees the disc from outside.
		bool outside = abs(o.y) > uISMLayer.y || any(greaterThan(abs(o), uBox));
		// From inside, a ray along the plane crosses it far off or not at all: the samples
		// gather about the camera instead, where its dust and light change most.
		if (!outside) {
			sc = min(sc, SC_INSIDE);
			tc = tbx.x;
		}
		vec2 ism = outside ? gal_ism(o + d * tc, tc * uPix) : vec2(1.0);
		disc = march_disc(o, d, tbx.x, tbx.y, tc, sc, jit, uFaint.x, ism, tv, leg, arc, sh);
	}
	vec3 sph = vec3(0.0);
	vec2 ts = sphere_hit(o, d, uSphereR);
	ts.x = max(ts.x, 0.0);
	if (ts.y > ts.x && uSphere.y > 0.0) {
		// About each spheroid's core: 0.3 cutoff radii, half a Hernquist scale, or for a measured
		// profile uSphereCore.
		float sc = max(uSphere.x < 0.5 ? uSphere.w * 0.3 : (uSphere.x < 1.5 ? uSphere.z * 0.5 : uSphereCore), 0.02);
		float tc = clamp(-dot(o, d), ts.x, ts.y);
		sph = march_sphere(o, d, ts.x, ts.y, tc, sc, jit, uFaint.y, tv, leg, arc, sh);
	}
	vec3 col = (disc + sph * uSphereCol) * uGain;
	if (uCatGain > 0.0) {
		vec3 s = transpose(uSunBasis) * d;
		vec2 uv = vec2(fract(atan(-s.z, s.x) / 6.2831853), 0.5 - asin(clamp(s.y, -1.0, 1.0)) / 3.1415927);
		col = max(col - uCatGain * cat_map(uv), vec3(0.0));
	}
	ALBEDO = col;
}
