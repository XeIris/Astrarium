#[compute]
#version 450
#extension GL_EXT_shader_explicit_arithmetic_types_float16 : enable
// BLACK HOLE, pass 1: Kerr null geodesics and the volumetric disc, at the lens scale
// (physics: docs/physics/lensing.md). The sky is evaluated on the resulting
// direction field at full resolution by shaders/sky/background.
// 8x4 = 32 threads: one Apple GPU SIMD-group aligned horizontally with the disc.
layout(local_size_x = 8, local_size_y = 4) in;

//   gMarch0   disc emission (rgb), transmittance (a)
//   gMarch1   outgoing direction as a delta from the undeflected ray (rgb),
//             log of the disc's luminance-weighted mean temperature (a)
layout(rgba16f, set = 0, binding = 0) uniform restrict writeonly image2D gMarch0;
layout(rgba16f, set = 0, binding = 1) uniform restrict writeonly image2D gMarch1;
layout(r8, set = 0, binding = 3) uniform restrict image2D gDiscMask;
layout(set = 0, binding = 4) uniform sampler3D tNoise;
layout(push_constant, std430) uniform Update { vec4 disc; } update;
const float BUILD_MASK = 1.0;
const float REUSE_MASK = 2.0;

#define LENS_DISC_SHADING
#include "res://shaders/lens/lens_common.gdshaderinc"

// The common one-hole scene can compile away the second hole's ray and disc paths.
layout(constant_id = 0) const bool SINGLE_HOLE = false;
// A scene without spin can compile away the rotating metric from every step.
layout(constant_id = 1) const bool NON_ROTATING = false;
#define holeCount (SINGLE_HOLE ? 1 : int(P.misc1.z + 0.5))

vec3 holePos(int k) { return P.holePosRs[k].xyz; }
float holeRs(int k) { return P.holePosRs[k].w; }
float holeA(int k) { return P.holeSpin[k].x; }
float holeRp(int k) { return P.holeRoot[k].w; }
float holeMaxDiscH(int k) { return P.holeCoef[k].w; }

// Kerr–Schild Cartesian form, with the spin along +Z (docs/physics/lensing.md):
// g = η + f k⊗k, f = 2r³/(r⁴ + a²Z²) and k = (1, (rX + aY)/(r² + a²), (rY − aX)/(r² + a²), Z/r),
// where r solves (X² + Y²)/(r² + a²) + Z²/r² = 1. Units of M.
void kerrSchild_init(vec3 X, float a, out float r, out float f, out vec3 k) {
	if (NON_ROTATING || a == 0.0) {
		r = max(length(X), 1e-6);
		float inv_r = 1.0 / r;
		k = X * inv_r;
		f = 2.0 * inv_r;
		return;
	}
	float a2 = a * a, z2 = X.z * X.z;
	float w = dot(X, X) - a2;
	float s = sqrt(0.25 * w * w + a2 * z2);
	float r2 = max(w >= 0.0 ? 0.5 * w + s : a2 * z2 / max(s - 0.5 * w, 1e-30), 1e-12);
	r = sqrt(r2);
	float inv_r = 1.0 / r;
	float inv_q = 1.0 / (r2 * r2 + a2 * z2);
	float inv_s = 1.0 / (r2 + a2);
	f = 2.0 * r * r2 * inv_q;
	k = vec3((r * X.x + a * X.y) * inv_s, (r * X.y - a * X.x) * inv_s, X.z * inv_r);
}

// Kerr–Schild step contribution in KS coordinates: fuses df and dkP along gr so
// fewer registers stay live across the 320-step rotating-hole loop.
void kerrSchild_step(vec3 X, float a, vec3 Pks, float pt, out float r, out vec3 dv_ks, out vec3 dp_ks) {
	float a2 = a * a, z2 = X.z * X.z;
	float w = dot(X, X) - a2;
	float s = sqrt(0.25 * w * w + a2 * z2);
	// The product of the roots avoids cancellation inside the ring radius.
	float r2 = max(w >= 0.0 ? 0.5 * w + s : a2 * z2 / max(s - 0.5 * w, 1e-30), 1e-12);
	float inv_r = inversesqrt(r2);
	r = r2 * inv_r;
	float q = r2 * r2 + a2 * z2;
	float inv_q = 1.0 / q;
	float S = r2 + a2;
	float inv_s = 1.0 / S;
	vec3 gr = vec3(X.xy * r, X.z * S * inv_r) * (r2 * inv_q);
	float two_r3 = 2.0 * r * r2;
	float f = two_r3 * inv_q;
	vec3 k = vec3((r * X.x + a * X.y) * inv_s, (r * X.y - a * X.x) * inv_s, X.z * inv_r);
	float Kp = -pt + dot(k, Pks);
	float fKp = f * Kp;
	dv_ks = fKp * k;
	// ∂ᵢkₓ = (∂ᵢr·(X − 2r kₓ) + rδᵢₓ + aδᵢᵧ)/S, ∂ᵢkᵧ alike, ∂ᵢk_z = δᵢ_z/r − Z∂ᵢr/r².
	float c = (dot(X.xy, Pks.xy) - 2.0 * r * dot(k.xy, Pks.xy)) * inv_s - X.z * Pks.z * (inv_r * inv_r);
	float gr_coef = 0.5 * Kp * ((6.0 * r2 - 2.0 * two_r3 * f) * inv_q) + f * c;
	dp_ks = Kp * (gr * gr_coef + f * vec3((r * Pks.x - a * Pks.y) * inv_s, (a * Pks.x + r * Pks.y) * inv_s, Pks.z * inv_r - Kp * a2 * X.z * inv_q));
}

// Scene → Kerr–Schild axes: the spin (KS +Z) points along scene −y, the disc's
// angular momentum (it orbits +x → +z). A proper rotation, so covectors map alike.
vec3 toKS(vec3 v) { return vec3(v.x, v.z, -v.y); }
vec3 fromKS(vec3 v) { return vec3(v.x, -v.z, v.y); }

float geodesic_hole(int k, vec3 pos, vec3 p, float pt, inout vec3 v, inout vec3 dp) {
	float rs = holeRs(k);
	float M = 0.5 * rs;
	vec3 rel = pos - holePos(k);
	float a = holeA(k);
	float rel2 = dot(rel, rel);
	if (NON_ROTATING || a == 0.0) {
		// Schwarzschild is spherically symmetric, so toKS/fromKS and M-scaling cancel.
		float r_sc = max(sqrt(rel2), 1e-6 * M);
		float inv_r = 1.0 / r_sc;
		vec3 ks = rel * inv_r;
		float f = rs * inv_r;
		float kdotp = dot(ks, p);
		float Kp = -pt + kdotp;
		float fKp = f * Kp;
		v -= fKp * ks;
		dp += (fKp * inv_r) * (p - ks * (kdotp + 0.5 * Kp));
		return r_sc;
	}
	if (rel2 > 576.0 * M * M) {
		// Beyond 24 M, O(a^2/r^2) < 0.0017; keep exact O(a/r) frame-dragging directly in scene axes.
		float inv_r = inversesqrt(rel2);
		vec3 gr = rel * inv_r;
		float am_ir = (a * M) * inv_r;
		vec3 ks = vec3(gr.x - am_ir * gr.z, gr.y, gr.z + am_ir * gr.x);
		float gr_p = dot(gr, p);
		float spin_p = am_ir * (gr.x * p.z - gr.z * p.x);
		float kdotp = gr_p + spin_p;
		float Kp = -pt + kdotp;
		float fKp = (rs * inv_r) * Kp;
		v -= fKp * ks;
		dp += (fKp * inv_r) * (vec3(p.x + am_ir * p.z, p.y, p.z - am_ir * p.x) - gr * (gr_p + 2.0 * spin_p + 0.5 * Kp));
		return rel2 * inv_r;
	}
	float invM = 1.0 / M;
	float r; vec3 dv_ks, dp_ks;
	kerrSchild_step(toKS(rel * invM), -a, toKS(p), pt, r, dv_ks, dp_ks);
	v -= fromKS(dv_ks);
	dp += fromKS(dp_ks) * invM;
	return r * M;
}

// Rays are traced forwards in the time reverse of the scene, which is Kerr with −a:
// ingoing Kerr–Schild coordinates are regular on that future horizon. H = ½gᵘᵛpᵤpᵥ with
// gᵘᵛ = η − Σ fₖ Kₖ⊗Kₖ (exact for one hole; the two-hole sum is illustrative). Returns
// dx/dλ, dp/dλ and each hole's Boyer–Lindquist-like r in scene units.
void geodesic(vec3 pos, vec3 p, float pt, out vec3 v, out vec3 dp, out float rh[MAX_HOLES]) {
	v = p; dp = vec3(0.0);
	for (int k = 0; k < MAX_HOLES; k++) {
		rh[k] = uintBitsToFloat(0x7f7fffffu);
		if (k >= holeCount) break;
		rh[k] = geodesic_hole(k, pos, p, pt, v, dp);
	}
}

void geodesic_mid(vec3 pos, vec3 p, float pt, out vec3 v, out vec3 dp) {
	v = p; dp = vec3(0.0);
	for (int k = 0; k < MAX_HOLES; k++) {
		if (k >= holeCount) break;
		geodesic_hole(k, pos, p, pt, v, dp);
	}
}

// Dimensionless exact outgoing Schwarzschild tail from coordinate velocity v1, with the
// O(a M^2 / r^2) Kerr–Schild azimuthal gauge twist unwound (< 0.15 mrad for a <= 0.998 at r >= 40 r_s).
vec3 asymptotic_outgoing(vec3 pos, vec3 v1, vec3 pCur, float pt) {
	vec3 uBase = normalize(v1);
	vec3 deltaSum = vec3(0.0);
	for (int k = 0; k < MAX_HOLES; k++) {
		if (k >= holeCount) break;
		float rs = holeRs(k);
		vec3 plRs = (pos - holePos(k)) / rs;
		float rRs = length(plRs);
		vec3 er = plRs / max(rRs, 1e-12);
		vec3 vk = v1;
		float a = holeA(k);
		if (!NON_ROTATING && a != 0.0) {
			float f = 1.0 / rRs;
			float am_ir = 0.5 * a * f;
			vec3 ks = vec3(er.x - am_ir * er.z, er.y, er.z + am_ir * er.x);
			float Kp = -pt + dot(ks, pCur);
			vk += (0.5 * f * Kp * am_ir) * vec3(-er.z, 0.0, er.x);
		}
		vec3 uk = normalize(vk);
		float c0 = dot(er, uk);
		vec3 perp = uk - er * c0;
		float s0 = length(perp);
		if (s0 < 1e-7) {
			deltaSum += uk - uBase;
			continue;
		}
		vec3 et = perp / s0;
		float u0 = 1.0 / rRs;
		float du0 = -u0 * (c0 / s0);
		float invB2 = du0 * du0 + u0 * u0 * (1.0 - u0);
		float phi = invB2 < LENS_CRIT_INVB2
			? schw_out_dphi_sub(u0, schw_solve_ut(invB2))
			: schw_out_dphi_sup(u0, invB2);
		vec3 dOut = normalize(er * cos(phi) + et * sin(phi));
		deltaSum += dOut - uBase;
	}
	return normalize(uBase + deltaSum);
}

void main() {
	ivec2 px = ivec2(gl_GlobalInvocationID.xy);
	ivec2 sz = imageSize(gMarch0);
	if (px.x >= sz.x || px.y >= sz.y) return;
	if (update.disc.x == REUSE_MASK && imageLoad(gDiscMask, px).r == 0.0) return;
	vec3 rd = lens_ray_dir(px, sz);

	// The photon leaves the camera along rd in the time-reversed scene: p = u + n, with u
	// a static observer (or, inside an ergosphere, the Kerr–Schild normal observer) and
	// n unit and orthogonal to it, so the camera measures energy 1.
	vec3 pos = camPos;
	vec3 p0 = rd;
	float pt = -1.0;
	bool captured = false;
	if (holeCount == 1) {
		float M = 0.5 * holeRs(0);
		float r, fk; vec3 kv;
		kerrSchild_init(toKS((camPos - holePos(0)) / M), -holeA(0), r, fk, kv);
		vec3 D = toKS(rd);
		float ut; vec3 us, w;
		if (fk < 1.0) {
			// The static frame's spatial metric is δ + f/(1 − f) k⊗k; its symmetric
			// inverse square root maps the local ray to a coordinate direction.
			float oneMinusF = 1.0 - fk;
			float sq = sqrt(oneMinusF);
			ut = 1.0 / sq; us = vec3(0.0);
			w = D - (1.0 - sq) * dot(kv, D) * kv;
		} else {
			float al = inversesqrt(1.0 + fk);
			ut = al * (1.0 + fk); us = -al * fk * kv;
			w = D * inversesqrt(1.0 + fk * dot(kv, D) * dot(kv, D));
		}
		float nt = fk < 1.0 ? fk * dot(kv, w) / (1.0 - fk) : 0.0;
		float put = ut + nt;
		vec3 pus = us + w;
		float kp = put + dot(kv, pus);
		pt = -put + fk * kp;
		p0 = fromKS(pus + fk * kp * kv);
		captured = r * M < holeRp(0);
	} else {
		// Two holes: the plain direction, with the energy that makes it null.
		float F = 0.0, B = 0.0, C = 0.0;
		vec3 D = toKS(rd);
		for (int k = 0; k < MAX_HOLES; k++) {
			if (k >= holeCount) break;
			float M = 0.5 * holeRs(k);
			float r, fk; vec3 kv;
			kerrSchild_init(toKS((camPos - holePos(k)) / M), -holeA(k), r, fk, kv);
			float c = dot(kv, D);
			F += fk; B += fk * c; C += fk * c * c;
		}
		pt = -(-B + sqrt(max(B * B + (1.0 + F) * (1.0 - C), 0.0))) / (1.0 + F);
	}
	// The bend accumulates separately so fp32 keeps it when it is tiny.
	vec3 dP = vec3(0.0);
	vec3 color = vec3(0.0);
	float trans = 1.0;
	bool entersDisc = false;
	float tSum = 0.0, tWeight = 0.0;      // luminance-weighted mean disc temperature

	float rsMax = P.camUp.w;
	float far   = P.camBack.w;
	int steps   = int(P.misc1.w + 0.5);

	vec3 v1 = p0;
	bool escaped = false;
	float nearest = 0.0;   // the last step's closest approach, in that hole's r_s
	for (int i = 0; i < steps && !captured; i++) {
		vec3 dp1; float rh[MAX_HOLES];
		geodesic(pos, p0 + dP, pt, v1, dp1, rh);
		// Adaptive step: fine near a horizon, larger in the weak field.
		float step = uintBitsToFloat(0x7f7fffffu);
		float minr = step;
		nearest = step;
		for (int k = 0; k < MAX_HOLES; k++) {
			if (k >= holeCount) break;
			float rs = holeRs(k);
			float rp = holeRp(k);
			float r  = rh[k];
			minr = min(minr, r);
			nearest = min(nearest, r / rs);
			if (r < rp) { captured = true; }

			// A floor of 0.1 r_s holds the near-extremal prograde edge to ~1%;
			// beyond 12 r_s the weak field tolerates a 0.22 step without drifting.
			float sf = r > 12.0 * rs ? 0.22 : 0.16;
			step = min(step, max(sf * (r - rp), 0.1 * rs));
		}
		if (captured) break;
		if (minr > far) { escaped = true; break; }
		// Analytic outgoing tail once outside every hole's strong-field and disc volume.
		bool allOut = true;
		for (int k = 0; k < MAX_HOLES; k++) {
			if (k >= holeCount) break;
			float rs = holeRs(k);
			float baseEsc = (!NON_ROTATING && holeA(k) > 0.0) ? 40.0 : 28.0;
			float escR = max(baseEsc * rs, (discOuter + 2.0) * rs);
			vec3 pl = pos - holePos(k);
			if (rh[k] <= escR || dot(pl, v1) <= 0.0) { allOut = false; break; }
		}
		if (allOut) {
			v1 = asymptotic_outgoing(pos, v1, p0 + dP, pt);
			escaped = true;
			break;
		}
		step = clamp(step, rsMax * 0.010, max(12.0 * rsMax, 0.22 * minr));

		// RK2 midpoint in the affine parameter, sized to the spatial step.
		float h = step * inversesqrt(dot(v1, v1));
		vec3 v2, dp2;
		geodesic_mid(pos + v1 * (0.5 * h), p0 + dP + dp1 * (0.5 * h), pt, v2, dp2);
		vec3 npos = pos + v2 * h;
		dP += dp2 * h;

		// Sub-step the volumetric disc along the curved RK2 arc at 0.7 H resolution.
		if (discIntensity > 0.0) {
			vec3 seg = npos - pos;
			vec3 bend = seg - v1 * h;
			float bendY = 0.25 * abs(bend.y);
			float bendXZ = 0.25 * length(bend.xz);
			vec3 pEnd = p0 + dP;
			for (int k = 0; k < MAX_HOLES; k++) {
				if (k >= holeCount) break;
				vec3 hp = holePos(k);
				float y0 = pos.y - hp.y;
				float y1 = npos.y - hp.y;
				// H(r) increases to the outer edge; density vanishes above 2.6 H(r).
				float slabH = 3.0 * holeMaxDiscH(k) + bendY;
				if (min(y0, y1) > slabH || max(y0, y1) < -slabH) continue;
				float rs = holeRs(k);
				float t0 = 0.0, t1 = 1.0;
				float dy = y1 - y0;
				float invDy = abs(dy) > 1e-6 * rs ? 1.0 / dy : 0.0;
				if (invDy != 0.0) {
					float ta = (-slabH - y0) * invDy;
					float tb = ( slabH - y0) * invDy;
					t0 = max(0.0, min(ta, tb));
					t1 = min(1.0, max(ta, tb));
				}
				if (t1 <= t0) continue;
				float outRs = discOuter * rs;
				float M = 0.5 * rs;
				float a = holeA(k);
				float a2M2 = a * a * M * M;
				float outRho = sqrt(outRs * outRs + a2M2);
				float rin = P.holeSpin[k].y;
				float rinRs = rin * rs;
				vec3 plA = (pos + seg * t0) - hp;
				vec3 plB = (pos + seg * t1) - hp;
				float rA2 = dot(plA.xz, plA.xz);
				float rB2 = dot(plB.xz, plB.xz);
				float rMax = sqrt(max(rA2, rB2)) + bendXZ;
				if (rMax < rinRs) continue;
				// Tighten the slab clip to the actual local scale height at rMax.
				float locSlab = 2.65 * scaleHeight(clamp(rMax, rinRs, outRs), rs) + bendY;
				if (min(y0, y1) > locSlab || max(y0, y1) < -locSlab) continue;
				if (invDy != 0.0) {
					float ta = (-locSlab - y0) * invDy;
					float tb = ( locSlab - y0) * invDy;
					t0 = max(t0, min(ta, tb));
					t1 = min(t1, max(ta, tb));
				}
				if (t1 <= t0) continue;
				float tm = 0.5 * (t0 + t1);
				vec3 plMid = (pos + tm * (seg + (tm - 1.0) * bend)) - hp;
				float spanLen = length(seg) * (t1 - t0);
				float rMid = length(plMid.xz);
				if (rMid > outRho + 0.5 * spanLen + bendXZ) continue;
				float Hest = scaleHeight(clamp(rMid, rinRs, outRs), rs);
				int nSub = clamp(int(ceil(spanLen / (0.7 * Hest))), 1, 16);
				float dt = (t1 - t0) / float(nSub);
				float subDl = (spanLen / float(nSub)) / rs;
				float invM = 1.0 / M;
				float invRs = 1.0 / rs;
				for (int s = 0; s < nSub; s++) {
					float ts = t0 + (float(s) + 0.5) * dt;
					vec3 pl = (pos + ts * (seg + (ts - 1.0) * bend)) - hp;
					// Boyer–Lindquist r in the equatorial plane: r² = ϖ² − a²M².
					float r2 = dot(pl.xz, pl.xz) - a2M2;
					if (r2 < rinRs * rinRs || r2 > outRs * outRs) continue;
					float r = sqrt(r2);
					float H = scaleHeight(r, rs);
					float y = pl.y / H;
					if (abs(y) > 2.6) continue;
					// Time changes turbulence, so even an empty sample can emit later.
					entersDisc = true;
					float dens = discDensityRs(pl, r * invRs, y, rin);
					if (dens <= 0.0015) continue;

					// Redshift from the conserved E = −pₜ and L = p_φ: the gas is on a prograde
					// circular orbit, which in the reversed scene runs at Ω = −1/(r^1.5 + a).
					vec3 pm = pEnd - dp2 * ((1.0 - ts) * h);
					float rM = r * invM;
					float sr = sqrt(rM);
					float r15 = rM * sr;
					float r075 = sr * sqrt(sr);
					float r15a = r15 + a;
					float ut = r15a * inversesqrt(max(r15 - 3.0 * sr + 2.0 * a, 1e-6)) / r075;
					// X = toKS(pl) = (pl.x, pl.z, -pl.y), Pk = toKS(pm) = (pm.x, pm.z, -pm.y)
					float L = (pl.x * pm.z - pl.z * pm.x) * invM;
					float g = clamp(1.0 / (ut * (-pt + L / r15a)), 0.04, 5.0);

					// Exact dI/dτ = S − I over the segment: I += S(1 − e^−τ). Path length in horizon
					// radii.
					float tau = dens * subDl * 4.5;
					float att = exp(-tau);
					float Tphys;
					vec3 add = trans * discSource(k, sr, g, dens, Tphys) * (1.0 - att);
					color += add;
					// weight by how much this sample actually contributed to the pixel
					float wt = dot(add, vec3(0.2126, 0.7152, 0.0722));
					tSum += wt * Tphys; tWeight += wt;
					trans *= att;
					if (trans < 0.004) break;
				}
				if (trans < 0.004) break;
			}
		}

		pos = npos;
		if (trans < 0.004) break;
	}
	// A ray still winding near a photon orbit when the steps run out is all but captured.
	if (!captured && !escaped && trans >= 0.004 && nearest < 4.0) captured = true;

	// hand over to the resolve pass. The direction is stored as a delta from the
	// undeflected ray, so fp16 spends its mantissa on the bend.
	vec3 d = normalize(v1);
	// Zeroing transmittance on capture retires a separate captured flag.
	float tr = captured ? 0.0 : trans;
	float Tmean = tWeight > 1e-9 ? tSum / tWeight : 0.0;

	imageStore(gMarch0, px, vec4(color, tr));
	imageStore(gMarch1, px, vec4(d - rd, Tmean > 1.0 ? log(Tmean) : 0.0));
	if (update.disc.x == BUILD_MASK) imageStore(gDiscMask, px, vec4(entersDisc ? 1.0 : 0.0));
}
