/* Native N-body loop; sim/physics.gd and sim/derive.gd remain the fallback.
 * Preserve arithmetic order and -ffp-contract=off for tools/nbodycheck.gd parity.
 * Buffer contract (sim/nbody.gd builds and reads it):
 *   step(state: PackedFloat64Array) -> PackedFloat64Array (same layout)
 *   header  [0] length   [1] n bodies   [2] remaining sim dt (yr, in/out)
 *           [3] max step [4] gw boost   [5] guard (sub-steps so far, in/out)
 *           [6] accepted call time (in/out)  [7] merger events (out)
 *           [8] resolution limited (out) [9] requested call time (in)
 *           [10] secular evolution on (in) [11] spare
 *   body k at NB_HDR + k·STRIDE:
 *           px py pz vx vy vz mass rs is_bh softening radius contact_au
 *           emits_gw alive post_newtonian, then the secular terms:
 *           wind Ṁ (M☉/yr) k2 time-lag (yr) spin Ω (rad/yr, in/out) I/M (AU²)
 *           donor, mass gained and mass given by Roche-lobe overflow (M☉, out), spare
 *   events at NB_HDR + n·STRIDE: (survivor k, absorbed k, separation) × up to n
 * It integrates until the time is used up, the 8000-step guard trips, or a
 * sub-step produced a merger, then returns so the orchestrator can run
 * handle_merger (which changes horizons and types and removes bodies) and call
 * again with what remains. */
#include <math.h>
#include <float.h>
#include <stdint.h>
#include <stdlib.h>
#include <string.h>
#include "kernels.h"
#ifdef __aarch64__
#include <arm_neon.h>
#endif

#define STRIDE 24
#define STEP_GUARD 8000
#define NB_STACK_N 256
#define NB_SQRT KERNEL_SQRT

enum { PX, PY, PZ, VX, VY, VZ, MASS, RS, ISBH, SOFT, RADIUS, CONTACT, EMITSGW, ALIVE, PN,
       MDOT, K2, LAG, SPIN, IOM, DONOR, GAINED, SHED };

static const double G = 4.0 * 3.141592653589793 * 3.141592653589793;   /* 4π², as (4·π)·π */
/* Rocketry.C_MS · Rocketry.YR_S / Rocketry.AU_M, in the same order as Physics.C. */
static const double C_LIGHT = 299792458.0 * 31558196.01824108 / 1.495978707e11;

/* `a || b` over numbers: 0 and NaN are falsy. */
static inline double jor(double a, double b) { return (a != 0.0 && !isnan(a)) ? a : b; }

typedef struct { double ax, ay, az, px, py, pz, old_pos[3], old_vel[3], w[3], pn_phi; unsigned char pn_ok; } Scratch;

/* Contiguous alive-body SoA view refreshed per substep to avoid 192-byte AoS strides. */
typedef struct {
	double *px, *py, *pz, *vx, *vy, *vz, *mass, *soft, *soft2, *ax, *ay, *az, *c_rad;
	int *orig;
	unsigned char *isbh;
} NbSoA;

static inline double distance_xyz(double x, double y, double z) {
	double squared = x * x + y * y + z * z;
	if (isfinite(squared) && squared >= DBL_MIN) return NB_SQRT(squared);
	double scale = jmax(fabs(x), jmax(fabs(y), fabs(z)));
	if (scale == 0.0 || !isfinite(scale)) return scale;
	x /= scale; y /= scale; z /= scale;
	return scale * NB_SQRT(x * x + y * y + z * z);
}

static double scaled_acceleration(double mass, double dist, double softened) {
	double factors[] = {G, mass, dist, softened, softened, softened};
	double mantissa = 1.0;
	int exponent = 0;
	for (int i = 0; i < 6; i++) {
		if (!isfinite(factors[i]) || factors[i] <= 0.0) return NAN;
		int shift;
		double value = frexp(factors[i], &shift) * 2.0;
		shift--;
		if (i < 3) { mantissa *= value; exponent += shift; }
		else { mantissa /= value; exponent -= shift; }
	}
	while (mantissa < 1.0) { mantissa *= 2.0; exponent--; }
	while (mantissa >= 2.0) { mantissa *= 0.5; exponent++; }
	double result = scalbn(mantissa, exponent);
	return isfinite(result) ? result : NAN;
}

static int finite_state(const double *B, int n) {
	for (int k = 0; k < n; k++) {
		const double *b = B + k * STRIDE;
		if (b[ALIVE] == 0.0) continue;
		if (!isfinite(b[MASS]) || b[MASS] <= 0.0) return 0;
		for (int c = PX; c <= VZ; c++) if (!isfinite(b[c])) return 0;
	}
	return 1;
}

static void restore_step(double *B, int n, const Scratch *S) {
	for (int k = 0; k < n; k++) {
		double *b = B + k * STRIDE;
		if (b[ALIVE] == 0.0) continue;
		for (int c = 0; c < 3; c++) { b[PX+c] = S[k].old_pos[c]; b[VX+c] = S[k].old_vel[c]; }
	}
}

/* Physics._pn_set and Physics._eih, operation for operation: the EIH 1PN terms on top
 * of the Newtonian accelerations saved in S[k].px/py/pz.
 * `reuse`: S[k].pn_ok and S[k].pn_phi already hold this position's set (the substep's second pass). */
static const double PN_LIMIT = 0.1;

static int eih(const double *B, int n, Scratch *S, int reuse) {
	if (!reuse) {
		for (int k = 0; k < n; k++) {
			const double *b = B + k * STRIDE;
			S[k].pn_ok = (b[ALIVE] != 0.0 && b[PN] != 0.0 && (b[ISBH] != 0.0 || b[SOFT] == 0.0)) ? 1 : 0;
		}
		double limit = PN_LIMIT * C_LIGHT * C_LIGHT;
		for (int i = 0; i < n; i++) {
			for (int j = i + 1; j < n; j++) {
				if (S[i].pn_ok == 0 || S[j].pn_ok == 0) continue;
				const double *a = B + i * STRIDE, *b = B + j * STRIDE;
				double r = distance_xyz(b[PX] - a[PX], b[PY] - a[PY], b[PZ] - a[PZ]);
				if (!(G * (a[MASS] + b[MASS]) / r < limit)) { S[i].pn_ok = 0; S[j].pn_ok = 0; }
			}
		}
		for (int i = 0; i < n; i++) {
			S[i].pn_phi = 0.0;
			if (S[i].pn_ok == 0) continue;
			const double *a = B + i * STRIDE;
			double sum = 0.0;
			for (int l = 0; l < n; l++) {
				if (l == i || S[l].pn_ok == 0) continue;
				const double *b = B + l * STRIDE;
				sum += G * b[MASS] / distance_xyz(b[PX] - a[PX], b[PY] - a[PY], b[PZ] - a[PZ]);
			}
			S[i].pn_phi = sum;
		}
	}
	double c2 = C_LIGHT * C_LIGHT;
	for (int i = 0; i < n; i++) {
		if (S[i].pn_ok == 0) continue;
		const double *a = B + i * STRIDE;
		double vi2 = a[VX] * a[VX] + a[VY] * a[VY] + a[VZ] * a[VZ];
		double cx = 0.0, cy = 0.0, cz = 0.0;
		for (int j = 0; j < n; j++) {
			if (j == i || S[j].pn_ok == 0) continue;
			const double *b = B + j * STRIDE;
			double dx = b[PX] - a[PX], dy = b[PY] - a[PY], dz = b[PZ] - a[PZ];
			double r = distance_xyz(dx, dy, dz);
			double mu = G * b[MASS];
			double inv_r3 = 1.0 / (r * r * r);
			double ajx = S[j].px, ajy = S[j].py, ajz = S[j].pz;
			double vj2 = b[VX] * b[VX] + b[VY] * b[VY] + b[VZ] * b[VZ];
			double vivj = a[VX] * b[VX] + a[VY] * b[VY] + a[VZ] * b[VZ];
			double nvj = -(dx * b[VX] + dy * b[VY] + dz * b[VZ]) / r;
			double xa = dx * ajx + dy * ajy + dz * ajz;
			double coef = -4.0 * S[i].pn_phi - S[j].pn_phi + vi2 + 2.0 * vj2 - 4.0 * vivj - 1.5 * nvj * nvj + 0.5 * xa;
			double t1 = mu * inv_r3 * coef;
			double s = -(dx * (4.0 * a[VX] - 3.0 * b[VX]) + dy * (4.0 * a[VY] - 3.0 * b[VY]) + dz * (4.0 * a[VZ] - 3.0 * b[VZ]));
			double t2 = mu * inv_r3 * s;
			double t3 = 3.5 * mu / r;
			cx += t1 * dx + t2 * (a[VX] - b[VX]) + t3 * ajx;
			cy += t1 * dy + t2 * (a[VY] - b[VY]) + t3 * ajy;
			cz += t1 * dz + t2 * (a[VZ] - b[VZ]) + t3 * ajz;
		}
		cx /= c2; cy /= c2; cz /= c2;
		if (isfinite(cx) && isfinite(cy) && isfinite(cz)) { S[i].ax += cx; S[i].ay += cy; S[i].az += cz; }
	}
	return 1;
}

static inline int newton_pair_scalar(const NbSoA *A, int i, int j, double *axi, double *ayi, double *azi) {
	double rx = A->px[j] - A->px[i], ry = A->py[j] - A->py[i], rz = A->pz[j] - A->pz[i];
	double dist = distance_xyz(rx, ry, rz);
	if (dist == 0.0) return 1;
	if (!isfinite(dist)) return 0;
	double inv = 1.0 / dist;
	double kernel, denominator, sa = 0.0, sb = 0.0;
	int bh = A->isbh[i] | A->isbh[j];
	if (bh) {
		denominator = dist * dist;
		kernel = G / denominator;
	} else {
		sa = A->soft[i];
		sb = A->soft[j];
		double d2 = dist * dist + 0.5 * (A->soft2[i] + A->soft2[j]);
		denominator = d2 * NB_SQRT(d2);
		kernel = G * dist / denominator;
	}
	double fA = kernel * A->mass[j], fB = kernel * A->mass[i];
	if (!isfinite(fA) || !isfinite(fB) || fA == 0.0 || fB == 0.0 || (kernel > 0.0 && kernel < DBL_MIN) || denominator < DBL_MIN || !isfinite(inv)) {
		double softened = dist;
		if (!bh) {
			double scale = jmax(dist, jmax(fabs(sa), fabs(sb)));
			double r = dist / scale, s1 = sa / scale, s2 = sb / scale;
			softened = scale * NB_SQRT(r * r + 0.5 * (s1 * s1 + s2 * s2));
		}
		fA = scaled_acceleration(A->mass[j], dist, softened);
		fB = scaled_acceleration(A->mass[i], dist, softened);
		if (!isfinite(fA) || !isfinite(fB)) return 0;
		rx /= dist; ry /= dist; rz /= dist;
	} else {
		rx *= inv; ry *= inv; rz *= inv;
	}
	*axi += rx * fA; *ayi += ry * fA; *azi += rz * fA;
	A->ax[j] += rx * -fB; A->ay[j] += ry * -fB; A->az[j] += rz * -fB;
	return 1;
}

/* Physics.compute_newtonian. */
static int compute_newtonian(double *B, int n, Scratch *S, NbSoA *A) {
	int m = 0;
	for (int k = 0; k < n; k++) {
		S[k].ax = 0.0; S[k].ay = 0.0; S[k].az = 0.0;
		const double *b = B + k * STRIDE;
		if (b[ALIVE] == 0.0) continue;
		A->px[m] = b[PX]; A->py[m] = b[PY]; A->pz[m] = b[PZ];
		A->mass[m] = b[MASS];
		A->soft[m] = b[SOFT];
		A->soft2[m] = b[SOFT] * b[SOFT];
		A->isbh[m] = b[ISBH] != 0.0 ? 1 : 0;
		A->ax[m] = 0.0; A->ay[m] = 0.0; A->az[m] = 0.0;
		A->orig[m] = k;
		m++;
	}
#ifdef __aarch64__
	const float64x2_t vG = vdupq_n_f64(G);
	const float64x2_t vhalf = vdupq_n_f64(0.5);
	const float64x2_t vone = vdupq_n_f64(1.0);
	const float64x2_t vzero = vdupq_n_f64(0.0);
	const float64x2_t vdbl_min = vdupq_n_f64(DBL_MIN);
	const float64x2_t vinf = vdupq_n_f64(INFINITY);
#endif
	for (int i = 0; i < m; i++) {
		double axi = A->ax[i], ayi = A->ay[i], azi = A->az[i];
		int j = i + 1;
#ifdef __aarch64__
		if (!A->isbh[i]) {
			float64x2_t vpx = vdupq_n_f64(A->px[i]), vpy = vdupq_n_f64(A->py[i]), vpz = vdupq_n_f64(A->pz[i]);
			float64x2_t vma = vdupq_n_f64(A->mass[i]), vsa2 = vdupq_n_f64(A->soft2[i]);
			for (; j + 4 <= m; j += 4) {
				if (A->isbh[j] | A->isbh[j + 1] | A->isbh[j + 2] | A->isbh[j + 3]) {
					for (int u = 0; u < 4; u++)
						if (!newton_pair_scalar(A, i, j + u, &axi, &ayi, &azi)) return 0;
					continue;
				}
				float64x2_t rx0 = vsubq_f64(vld1q_f64(A->px + j), vpx);
				float64x2_t ry0 = vsubq_f64(vld1q_f64(A->py + j), vpy);
				float64x2_t rz0 = vsubq_f64(vld1q_f64(A->pz + j), vpz);
				float64x2_t rx1 = vsubq_f64(vld1q_f64(A->px + j + 2), vpx);
				float64x2_t ry1 = vsubq_f64(vld1q_f64(A->py + j + 2), vpy);
				float64x2_t rz1 = vsubq_f64(vld1q_f64(A->pz + j + 2), vpz);
				float64x2_t sq0 = vaddq_f64(vaddq_f64(vmulq_f64(rx0, rx0), vmulq_f64(ry0, ry0)), vmulq_f64(rz0, rz0));
				float64x2_t sq1 = vaddq_f64(vaddq_f64(vmulq_f64(rx1, rx1), vmulq_f64(ry1, ry1)), vmulq_f64(rz1, rz1));
				float64x2_t dist0 = vsqrtq_f64(sq0), dist1 = vsqrtq_f64(sq1);
				float64x2_t inv0 = vdivq_f64(vone, dist0), inv1 = vdivq_f64(vone, dist1);
				float64x2_t d20 = vaddq_f64(vmulq_f64(dist0, dist0), vmulq_f64(vhalf, vaddq_f64(vsa2, vld1q_f64(A->soft2 + j))));
				float64x2_t d21 = vaddq_f64(vmulq_f64(dist1, dist1), vmulq_f64(vhalf, vaddq_f64(vsa2, vld1q_f64(A->soft2 + j + 2))));
				float64x2_t den0 = vmulq_f64(d20, vsqrtq_f64(d20)), den1 = vmulq_f64(d21, vsqrtq_f64(d21));
				float64x2_t ker0 = vdivq_f64(vmulq_f64(vG, dist0), den0);
				float64x2_t ker1 = vdivq_f64(vmulq_f64(vG, dist1), den1);
				float64x2_t fA0 = vmulq_f64(ker0, vld1q_f64(A->mass + j)),     fB0 = vmulq_f64(ker0, vma);
				float64x2_t fA1 = vmulq_f64(ker1, vld1q_f64(A->mass + j + 2)), fB1 = vmulq_f64(ker1, vma);
				uint64x2_t ok0 = vandq_u64(vandq_u64(vcgeq_f64(sq0, vdbl_min), vcltq_f64(sq0, vinf)),
					vandq_u64(vcgeq_f64(den0, vdbl_min), vcgeq_f64(ker0, vdbl_min)));
				ok0 = vandq_u64(ok0, vandq_u64(vandq_u64(vcgtq_f64(fA0, vzero), vcltq_f64(fA0, vinf)),
					vandq_u64(vandq_u64(vcgtq_f64(fB0, vzero), vcltq_f64(fB0, vinf)), vcltq_f64(inv0, vinf))));
				uint64x2_t ok1 = vandq_u64(vandq_u64(vcgeq_f64(sq1, vdbl_min), vcltq_f64(sq1, vinf)),
					vandq_u64(vcgeq_f64(den1, vdbl_min), vcgeq_f64(ker1, vdbl_min)));
				ok1 = vandq_u64(ok1, vandq_u64(vandq_u64(vcgtq_f64(fA1, vzero), vcltq_f64(fA1, vinf)),
					vandq_u64(vandq_u64(vcgtq_f64(fB1, vzero), vcltq_f64(fB1, vinf)), vcltq_f64(inv1, vinf))));
				uint64x2_t ok = vandq_u64(ok0, ok1);
				if ((vgetq_lane_u64(ok, 0) & vgetq_lane_u64(ok, 1)) != 0) {
					float64x2_t ux0 = vmulq_f64(rx0, inv0), uy0 = vmulq_f64(ry0, inv0), uz0 = vmulq_f64(rz0, inv0);
					float64x2_t ux1 = vmulq_f64(rx1, inv1), uy1 = vmulq_f64(ry1, inv1), uz1 = vmulq_f64(rz1, inv1);
					float64x2_t dax0 = vmulq_f64(ux0, fA0), day0 = vmulq_f64(uy0, fA0), daz0 = vmulq_f64(uz0, fA0);
					float64x2_t dax1 = vmulq_f64(ux1, fA1), day1 = vmulq_f64(uy1, fA1), daz1 = vmulq_f64(uz1, fA1);
					/* Exact j-order accumulation into body i. */
					axi = (((axi + vgetq_lane_f64(dax0, 0)) + vgetq_lane_f64(dax0, 1)) + vgetq_lane_f64(dax1, 0)) + vgetq_lane_f64(dax1, 1);
					ayi = (((ayi + vgetq_lane_f64(day0, 0)) + vgetq_lane_f64(day0, 1)) + vgetq_lane_f64(day1, 0)) + vgetq_lane_f64(day1, 1);
					azi = (((azi + vgetq_lane_f64(daz0, 0)) + vgetq_lane_f64(daz0, 1)) + vgetq_lane_f64(daz1, 0)) + vgetq_lane_f64(daz1, 1);
					float64x2_t nfB0 = vnegq_f64(fB0), nfB1 = vnegq_f64(fB1);
					vst1q_f64(A->ax + j,     vaddq_f64(vld1q_f64(A->ax + j),     vmulq_f64(ux0, nfB0)));
					vst1q_f64(A->ay + j,     vaddq_f64(vld1q_f64(A->ay + j),     vmulq_f64(uy0, nfB0)));
					vst1q_f64(A->az + j,     vaddq_f64(vld1q_f64(A->az + j),     vmulq_f64(uz0, nfB0)));
					vst1q_f64(A->ax + j + 2, vaddq_f64(vld1q_f64(A->ax + j + 2), vmulq_f64(ux1, nfB1)));
					vst1q_f64(A->ay + j + 2, vaddq_f64(vld1q_f64(A->ay + j + 2), vmulq_f64(uy1, nfB1)));
					vst1q_f64(A->az + j + 2, vaddq_f64(vld1q_f64(A->az + j + 2), vmulq_f64(uz1, nfB1)));
				} else {
					for (int u = 0; u < 4; u++)
						if (!newton_pair_scalar(A, i, j + u, &axi, &ayi, &azi)) return 0;
				}
			}
		}
#endif
		for (; j < m; j++) {
			if (!newton_pair_scalar(A, i, j, &axi, &ayi, &azi)) return 0;
		}
		A->ax[i] = axi; A->ay[i] = ayi; A->az[i] = azi;
	}
	for (int i = 0; i < m; i++) {
		if (!isfinite(A->ax[i]) || !isfinite(A->ay[i]) || !isfinite(A->az[i])) return 0;
		int k = A->orig[i];
		S[k].ax = A->ax[i]; S[k].ay = A->ay[i]; S[k].az = A->az[i];
	}
	return 1;
}

static inline int dyn_pair_scalar(const NbSoA *A, int i, int j, double *t_min) {
	double sep = distance_xyz(A->px[i] - A->px[j], A->py[i] - A->py[j], A->pz[i] - A->pz[j]);
	double mu = G * (A->mass[i] + A->mass[j]);
	if (!isfinite(sep) || !isfinite(mu) || mu <= 0.0) return 0;
	double fall_squared = (sep * sep * sep) / mu;
	double t_fall = NB_SQRT(fall_squared);
	if (sep > 0.0 && (fall_squared == 0.0 || !isfinite(fall_squared))) t_fall = (NB_SQRT(sep) / NB_SQRT(mu)) * sep;
	double vrel = distance_xyz(A->vx[i] - A->vx[j], A->vy[i] - A->vy[j], A->vz[i] - A->vz[j]);
	if (!isfinite(vrel)) return 0;
	double t_fly = vrel > 0.0 ? sep / vrel : INFINITY;
	*t_min = jmin(*t_min, jmin(0.05 * t_fall, 0.08 * t_fly));
	return 1;
}

/* Smallest resolved-needs timescale among bodies (Derive.dynamic_step). */
static double dynamic_step(const double *B, int n, double max_step, NbSoA *A) {
	int m = 0;
	for (int k = 0; k < n; k++) {
		const double *b = B + k * STRIDE;
		if (b[ALIVE] == 0.0) continue;
		A->px[m] = b[PX]; A->py[m] = b[PY]; A->pz[m] = b[PZ];
		A->vx[m] = b[VX]; A->vy[m] = b[VY]; A->vz[m] = b[VZ];
		A->mass[m] = b[MASS];
		m++;
	}
	double t_min = max_step;
#ifdef __aarch64__
	const float64x2_t vG = vdupq_n_f64(G);
	const float64x2_t v005 = vdupq_n_f64(0.05);
	const float64x2_t v008 = vdupq_n_f64(0.08);
	const float64x2_t vzero = vdupq_n_f64(0.0);
	const float64x2_t vdbl_min = vdupq_n_f64(DBL_MIN);
	const float64x2_t vinf = vdupq_n_f64(INFINITY);
	float64x2_t vtmin0 = vdupq_n_f64(max_step), vtmin1 = vtmin0;
#endif
	for (int i = 0; i < m; i++) {
		int j = i + 1;
#ifdef __aarch64__
		float64x2_t vpx = vdupq_n_f64(A->px[i]), vpy = vdupq_n_f64(A->py[i]), vpz = vdupq_n_f64(A->pz[i]);
		float64x2_t vvx = vdupq_n_f64(A->vx[i]), vvy = vdupq_n_f64(A->vy[i]), vvz = vdupq_n_f64(A->vz[i]);
		float64x2_t vma = vdupq_n_f64(A->mass[i]);
		for (; j + 4 <= m; j += 4) {
			float64x2_t dx0 = vsubq_f64(vpx, vld1q_f64(A->px + j)),     dy0 = vsubq_f64(vpy, vld1q_f64(A->py + j)),     dz0 = vsubq_f64(vpz, vld1q_f64(A->pz + j));
			float64x2_t dx1 = vsubq_f64(vpx, vld1q_f64(A->px + j + 2)), dy1 = vsubq_f64(vpy, vld1q_f64(A->py + j + 2)), dz1 = vsubq_f64(vpz, vld1q_f64(A->pz + j + 2));
			float64x2_t sq0 = vaddq_f64(vaddq_f64(vmulq_f64(dx0, dx0), vmulq_f64(dy0, dy0)), vmulq_f64(dz0, dz0));
			float64x2_t sq1 = vaddq_f64(vaddq_f64(vmulq_f64(dx1, dx1), vmulq_f64(dy1, dy1)), vmulq_f64(dz1, dz1));
			float64x2_t sep0 = vsqrtq_f64(sq0), sep1 = vsqrtq_f64(sq1);
			float64x2_t mu0 = vmulq_f64(vG, vaddq_f64(vma, vld1q_f64(A->mass + j)));
			float64x2_t mu1 = vmulq_f64(vG, vaddq_f64(vma, vld1q_f64(A->mass + j + 2)));
			float64x2_t fsq0 = vdivq_f64(vmulq_f64(vmulq_f64(sep0, sep0), sep0), mu0);
			float64x2_t fsq1 = vdivq_f64(vmulq_f64(vmulq_f64(sep1, sep1), sep1), mu1);
			float64x2_t ux0 = vsubq_f64(vvx, vld1q_f64(A->vx + j)),     uy0 = vsubq_f64(vvy, vld1q_f64(A->vy + j)),     uz0 = vsubq_f64(vvz, vld1q_f64(A->vz + j));
			float64x2_t ux1 = vsubq_f64(vvx, vld1q_f64(A->vx + j + 2)), uy1 = vsubq_f64(vvy, vld1q_f64(A->vy + j + 2)), uz1 = vsubq_f64(vvz, vld1q_f64(A->vz + j + 2));
			float64x2_t vsq0 = vaddq_f64(vaddq_f64(vmulq_f64(ux0, ux0), vmulq_f64(uy0, uy0)), vmulq_f64(uz0, uz0));
			float64x2_t vsq1 = vaddq_f64(vaddq_f64(vmulq_f64(ux1, ux1), vmulq_f64(uy1, uy1)), vmulq_f64(uz1, uz1));
			uint64x2_t ok0 = vandq_u64(vandq_u64(vcgeq_f64(sq0, vdbl_min), vcltq_f64(sq0, vinf)),
				vandq_u64(vandq_u64(vcgtq_f64(mu0, vzero), vcltq_f64(mu0, vinf)),
					vandq_u64(vandq_u64(vcgtq_f64(fsq0, vzero), vcltq_f64(fsq0, vinf)),
						vandq_u64(vcgeq_f64(vsq0, vdbl_min), vcltq_f64(vsq0, vinf)))));
			uint64x2_t ok1 = vandq_u64(vandq_u64(vcgeq_f64(sq1, vdbl_min), vcltq_f64(sq1, vinf)),
				vandq_u64(vandq_u64(vcgtq_f64(mu1, vzero), vcltq_f64(mu1, vinf)),
					vandq_u64(vandq_u64(vcgtq_f64(fsq1, vzero), vcltq_f64(fsq1, vinf)),
						vandq_u64(vcgeq_f64(vsq1, vdbl_min), vcltq_f64(vsq1, vinf)))));
			uint64x2_t ok = vandq_u64(ok0, ok1);
			if ((vgetq_lane_u64(ok, 0) & vgetq_lane_u64(ok, 1)) != 0) {
				float64x2_t tf0 = vsqrtq_f64(fsq0), tf1 = vsqrtq_f64(fsq1);
				float64x2_t vr0 = vsqrtq_f64(vsq0), vr1 = vsqrtq_f64(vsq1);
				float64x2_t tl0 = vdivq_f64(sep0, vr0), tl1 = vdivq_f64(sep1, vr1);
				vtmin0 = vminq_f64(vtmin0, vminq_f64(vmulq_f64(v005, tf0), vmulq_f64(v008, tl0)));
				vtmin1 = vminq_f64(vtmin1, vminq_f64(vmulq_f64(v005, tf1), vmulq_f64(v008, tl1)));
			} else {
				for (int u = 0; u < 4; u++) if (!dyn_pair_scalar(A, i, j + u, &t_min)) return NAN;
			}
		}
#endif
		for (; j < m; j++) {
			if (!dyn_pair_scalar(A, i, j, &t_min)) return NAN;
		}
	}
#ifdef __aarch64__
	float64x2_t vm = vminq_f64(vtmin0, vtmin1);
	t_min = jmin(t_min, jmin(vgetq_lane_f64(vm, 0), vgetq_lane_f64(vm, 1)));
#endif
	return t_min;
}

/* Physics.YOSHIDA_W1 / W0: fourth-order composition of leapfrog substeps. */
static const double YOSHIDA_W1 = 1.3512071919596578;
static const double YOSHIDA_W0 = 1.0 - 2.0 * 1.3512071919596578;

/* Physics._leapfrog_substep: drift–kick–drift, the kick's 1PN term at the mean velocity. */
static int leapfrog_substep(double *B, int n, double dt, Scratch *S, NbSoA *A, int pn) {
	double half = 0.5 * dt;
	for (int k = 0; k < n; k++) {
		double *b = B + k * STRIDE;
		if (b[ALIVE] == 0.0) continue;
		b[PX] += b[VX] * half; b[PY] += b[VY] * half; b[PZ] += b[VZ] * half;
	}
	if (!finite_state(B, n) || !compute_newtonian(B, n, S, A)) return 0;
	if (pn) {
		for (int k = 0; k < n; k++) {
			double *b = B + k * STRIDE;
			if (b[ALIVE] == 0.0) continue;
			S[k].px = S[k].ax; S[k].py = S[k].ay; S[k].pz = S[k].az;
			S[k].w[0] = b[VX]; S[k].w[1] = b[VY]; S[k].w[2] = b[VZ];
		}
		if (!eih(B, n, S, 0)) return 0;
		for (int k = 0; k < n; k++) {
			double *b = B + k * STRIDE;
			if (b[ALIVE] == 0.0) continue;
			b[VX] = S[k].w[0] + S[k].ax * half; b[VY] = S[k].w[1] + S[k].ay * half; b[VZ] = S[k].w[2] + S[k].az * half;
			S[k].ax = S[k].px; S[k].ay = S[k].py; S[k].az = S[k].pz;
		}
		if (!eih(B, n, S, 1)) return 0;
		for (int k = 0; k < n; k++) {
			double *b = B + k * STRIDE;
			if (b[ALIVE] == 0.0) continue;
			b[VX] = S[k].w[0]; b[VY] = S[k].w[1]; b[VZ] = S[k].w[2];
		}
	}
	for (int k = 0; k < n; k++) {
		double *b = B + k * STRIDE;
		if (b[ALIVE] == 0.0) continue;
		b[VX] += S[k].ax * dt; b[VY] += S[k].ay * dt; b[VZ] += S[k].az * dt;
		b[PX] += b[VX] * half; b[PY] += b[VY] * half; b[PZ] += b[VZ] * half;
	}
	return finite_state(B, n);
}

static int integrate(double *B, int n, double dt, Scratch *S, NbSoA *A) {
	int pn = 0;
	for (int k = 0; k < n; k++) {
		const double *b = B + k * STRIDE;
		if (b[ALIVE] != 0.0 && b[PN] != 0.0) pn = 1;
	}
	for (int k = 0; k < n; k++) for (int c = 0; c < 3; c++) {
		S[k].old_pos[c] = B[k*STRIDE+PX+c]; S[k].old_vel[c] = B[k*STRIDE+VX+c];
	}
	const double w[3] = { YOSHIDA_W1, YOSHIDA_W0, YOSHIDA_W1 };
	for (int s = 0; s < 3; s++)
		if (!leapfrog_substep(B, n, w[s] * dt, S, A, pn)) { restore_step(B, n, S); return 0; }
	for (int k = 0; k < n; k++) {
		const double *b = B + k * STRIDE;
		if (b[ALIVE] == 0.0) continue;
		/* Accept no time when a force-free mover's entire drift disappears. */
		if (S[k].ax == 0.0 && S[k].ay == 0.0 && S[k].az == 0.0 &&
			(S[k].old_vel[0] != 0.0 || S[k].old_vel[1] != 0.0 || S[k].old_vel[2] != 0.0) &&
			b[PX] == S[k].old_pos[0] && b[PY] == S[k].old_pos[1] && b[PZ] == S[k].old_pos[2]) {
			restore_step(B, n, S); return 0;
		}
	}
	return 1;
}

/* Illustrative quadrupole-power drag; window, boost and kick cap alter rates. */
static void apply_gw(double *B, int n, double dt, double boost) {
	const double G3 = pow(G, 3.0), C5 = pow(C_LIGHT, 5.0);
	for (int i = 0; i < n; i++) {
		double *a = B + i * STRIDE;
		if (a[ALIVE] == 0.0 || a[EMITSGW] == 0.0) continue;
		for (int j = i + 1; j < n; j++) {
			double *b = B + j * STRIDE;
			if (b[ALIVE] == 0.0 || b[EMITSGW] == 0.0) continue;
			double rx = b[PX] - a[PX], ry = b[PY] - a[PY], rz = b[PZ] - a[PZ];
			double r = distance_xyz(rx, ry, rz);
			double cSum = jor(jor(a[CONTACT], a[RADIUS]), a[RS]) + jor(jor(b[CONTACT], b[RADIUS]), b[RS]);
			if (r > 400.0 * cSum || r < cSum * 0.5) continue;
			double vx = b[VX] - a[VX], vy = b[VY] - a[VY], vz = b[VZ] - a[VZ];
			double m1 = a[MASS], m2 = b[MASS], M = m1 + m2, mu = m1 * m2 / M;
			/* Physics.apply_gw_reaction: Peters & Mathews instantaneous power. */
			double v2 = vx * vx + vy * vy + vz * vz;
			double rdot = (rx * vx + ry * vy + rz * vz) / r;
			double dEdt = (8.0 / 15.0) * G3 * m1 * m1 * m2 * m2 * (12.0 * v2 - 11.0 * rdot * rdot) / (C5 * pow(r, 4.0)) * boost;
			double vrelMag = jmax(NB_SQRT(vx * vx + vy * vy + vz * vz), 1e-6);
			double dragAcc = dEdt / (mu * vrelMag);
			double maxKick = 0.0025 * vrelMag;
			if (dragAcc * dt > maxKick) dragAcc = maxKick / dt;
			double s = 1.0 / vrelMag;
			vx *= s; vy *= s; vz *= s;
			double ka = dragAcc * (mu / m1) * dt;
			double kb = -dragAcc * (mu / m2) * dt;
			a[VX] += vx * ka; a[VY] += vy * ka; a[VZ] += vz * ka;
			b[VX] += vx * kb; b[VY] += vy * kb; b[VZ] += vz * kb;
		}
	}
}

/* Physics.apply_secular, operation for operation: winds, Hut's tides, Roche-lobe
 * overflow. Derivations: docs/physics/secular.md. */
static const double TIDE_REACH = 200.0;
static void apply_secular(double *B, int n, double dt) {
	for (int k = 0; k < n; k++) {
		double *b = B + k * STRIDE;
		if (b[ALIVE] == 0.0 || !(b[MDOT] > 0.0)) continue;
		double dm = jmin(b[MDOT] * dt, 0.001 * b[MASS]);
		b[MASS] -= dm;
	}
	for (int i = 0; i < n; i++) {
		double *a = B + i * STRIDE;
		if (a[ALIVE] == 0.0 || !(a[K2] > 0.0) || !(a[LAG] > 0.0) || !(a[RADIUS] > 0.0) || !(a[IOM] > 0.0)) continue;
		for (int j = 0; j < n; j++) {
			double *b = B + j * STRIDE;
			if (j == i || b[ALIVE] == 0.0) continue;
			double rx = b[PX] - a[PX], ry = b[PY] - a[PY], rz = b[PZ] - a[PZ];
			double r = distance_xyz(rx, ry, rz);
			double R = a[RADIUS];
			if (!(r > R) || r > TIDE_REACH * R) continue;
			double vx = b[VX] - a[VX], vy = b[VY] - a[VY], vz = b[VZ] - a[VZ];
			double ux = rx / r, uy = ry / r, uz = rz / r;
			double rdot = ux * vx + uy * vy + uz * vz;
			double hx = ry * vz - rz * vy, hy = rz * vx - rx * vz, hz = rx * vy - ry * vx;
			double h = distance_xyz(hx, hy, hz);
			double mi = a[MASS], mj = b[MASS];
			double A = 1.5 * a[K2] * G * mj * mj * pow(R, 5.0) * a[LAG] / pow(r, 7.0);
			double inv_mu = 1.0 / mi + 1.0 / mj;
			double fr = -3.0 * A * rdot / r;
			if (fabs(fr * inv_mu * dt) > 0.5 * fabs(rdot)) fr = -0.5 * rdot / (inv_mu * dt);
			double tx = 0.0, ty = 0.0, tz = 0.0, ft = 0.0;
			if (h > 0.0) {
				double w = a[SPIN] - h / (r * r);
				ft = A * w;
				double dW = (r * ft * dt / (mi * a[IOM]) + ft * inv_mu * dt / r);
				if (fabs(dW) > 0.5 * fabs(w)) ft *= 0.5 * fabs(w) / fabs(dW);
				/* θ̂ = ĥ × r̂, the direction of orbital motion */
				tx = (hy * uz - hz * uy) / h; ty = (hz * ux - hx * uz) / h; tz = (hx * uy - hy * ux) / h;
			}
			double fx = fr * ux + ft * tx, fy = fr * uy + ft * ty, fz = fr * uz + ft * tz;
			double kb = dt / mj, ka = dt / mi;
			b[VX] += fx * kb; b[VY] += fy * kb; b[VZ] += fz * kb;
			a[VX] -= fx * ka; a[VY] -= fy * ka; a[VZ] -= fz * ka;
			a[SPIN] -= r * ft * dt / (mi * a[IOM]);
		}
	}
	for (int d = 0; d < n; d++) {
		double *b = B + d * STRIDE;
		if (b[ALIVE] == 0.0 || b[DONOR] == 0.0 || !(b[RADIUS] > 0.0)) continue;
		int best = -1;
		double pull = 0.0, sep = 0.0;
		for (int k = 0; k < n; k++) {
			double *o = B + k * STRIDE;
			if (k == d || o[ALIVE] == 0.0) continue;
			double r = distance_xyz(o[PX] - b[PX], o[PY] - b[PY], o[PZ] - b[PZ]);
			if (!(r > 0.0)) continue;
			double t = o[MASS] / (r * r * r);
			if (t > pull) { pull = t; best = k; sep = r; }
		}
		if (best < 0) continue;
		double *a = B + best * STRIDE;
		/* Eggleton (1983) */
		double q = b[MASS] / a[MASS];
		double q13 = pow(q, 1.0 / 3.0), q23 = q13 * q13;
		double RL = sep * 0.49 * q23 / (0.6 * q23 + log(1.0 + q13));
		if (!(b[RADIUS] > RL)) continue;
		/* Hurley, Tout & Pols (2002) eq. 58 */
		double x = log(b[RADIUS] / RL), mm = jmin(b[MASS], 5.0);
		double dm = jmin(3e-6 * mm * mm * x * x * x * dt, 0.001 * b[MASS]);
		double ma = a[MASS] + dm;
		a[VX] = (a[MASS] * a[VX] + dm * b[VX]) / ma;
		a[VY] = (a[MASS] * a[VY] + dm * b[VY]) / ma;
		a[VZ] = (a[MASS] * a[VZ] + dm * b[VZ]) / ma;
		a[MASS] = ma;
		b[MASS] -= dm;
		a[GAINED] += dm;
		b[SHED] += dm;
	}
}

/* Collision / accretion resolution (Physics collisions). */
static int resolve_collisions_scalar(double *B, int n, double *ev, int *limited) {
	int count = 0;
	for (int i = 0; i < n; i++) {
		double *a = B + i * STRIDE;
		if (a[ALIVE] == 0.0) continue;
		for (int j = i + 1; j < n; j++) {
			double *b = B + j * STRIDE;
			if (b[ALIVE] == 0.0) continue;
			double dx = b[PX] - a[PX], dy = b[PY] - a[PY], dz = b[PZ] - a[PZ];
			double d = distance_xyz(dx, dy, dz);
			double ca = a[ISBH] != 0.0 ? a[RS] : jor(a[CONTACT], a[RADIUS]);
			double cb = b[ISBH] != 0.0 ? b[RS] : jor(b[CONTACT], b[RADIUS]);
			if (!isfinite(d) || !isfinite(ca + cb)) { *limited = 1; return count; }
			if (d > ca + cb) continue;
			int big = a[MASS] >= b[MASS] ? i : j;
			int small = big == i ? j : i;
			double *g = B + big * STRIDE, *s = B + small * STRIDE;
			double M = g[MASS] + s[MASS];
			double invM = 1.0 / M, pos[3], vel[3];
			if (!isfinite(M) || M <= 0.0) { *limited = 1; return count; }
			for (int c = 0; c < 3; c++) {
				vel[c] = (g[VX + c] * g[MASS] + s[VX + c] * s[MASS]) * invM;
				pos[c] = (g[PX + c] * g[MASS] + s[PX + c] * s[MASS]) * invM;
				if (!isfinite(vel[c]) || !isfinite(pos[c])) { *limited = 1; return count; }
			}
			for (int c = 0; c < 3; c++) { g[PX+c] = pos[c]; g[VX+c] = vel[c]; }
			g[MASS] = M;
			s[ALIVE] = 0.0;
			if (count < n) {
				ev[count * 3 + 0] = (double)big;
				ev[count * 3 + 1] = (double)small;
				ev[count * 3 + 2] = d;
			}
			count++;
			if (a[ALIVE] == 0.0) break;
		}
	}
	return count;
}

/* Fast sqrt-free collision broadphase; falls back to exact scalar whenever any pair is
 * within a conservative margin of contact or non-finite. */
static int resolve_collisions(double *B, int n, double *ev, int *limited, NbSoA *A) {
	int m = 0;
	for (int k = 0; k < n; k++) {
		const double *b = B + k * STRIDE;
		if (b[ALIVE] == 0.0) continue;
		double cr = b[ISBH] != 0.0 ? b[RS] : jor(b[CONTACT], b[RADIUS]);
		if (!isfinite(cr) || cr < 0.0 || cr > 1e150) return resolve_collisions_scalar(B, n, ev, limited);
		A->px[m] = b[PX]; A->py[m] = b[PY]; A->pz[m] = b[PZ];
		A->c_rad[m] = cr;
		m++;
	}
#ifdef __aarch64__
	const float64x2_t vpad = vdupq_n_f64(1.000001);
	const float64x2_t vdbl_min = vdupq_n_f64(DBL_MIN);
	const float64x2_t vinf = vdupq_n_f64(INFINITY);
#endif
	for (int i = 0; i < m; i++) {
		int j = i + 1;
#ifdef __aarch64__
		float64x2_t vpx = vdupq_n_f64(A->px[i]), vpy = vdupq_n_f64(A->py[i]), vpz = vdupq_n_f64(A->pz[i]);
		float64x2_t vca = vdupq_n_f64(A->c_rad[i]);
		for (; j + 4 <= m; j += 4) {
			float64x2_t dx0 = vsubq_f64(vld1q_f64(A->px + j), vpx);
			float64x2_t dy0 = vsubq_f64(vld1q_f64(A->py + j), vpy);
			float64x2_t dz0 = vsubq_f64(vld1q_f64(A->pz + j), vpz);
			float64x2_t dx1 = vsubq_f64(vld1q_f64(A->px + j + 2), vpx);
			float64x2_t dy1 = vsubq_f64(vld1q_f64(A->py + j + 2), vpy);
			float64x2_t dz1 = vsubq_f64(vld1q_f64(A->pz + j + 2), vpz);
			float64x2_t sq0 = vaddq_f64(vaddq_f64(vmulq_f64(dx0, dx0), vmulq_f64(dy0, dy0)), vmulq_f64(dz0, dz0));
			float64x2_t sq1 = vaddq_f64(vaddq_f64(vmulq_f64(dx1, dx1), vmulq_f64(dy1, dy1)), vmulq_f64(dz1, dz1));
			float64x2_t cs0 = vaddq_f64(vca, vld1q_f64(A->c_rad + j));
			float64x2_t cs1 = vaddq_f64(vca, vld1q_f64(A->c_rad + j + 2));
			float64x2_t thr0 = vmulq_f64(vmulq_f64(cs0, cs0), vpad);
			float64x2_t thr1 = vmulq_f64(vmulq_f64(cs1, cs1), vpad);
			uint64x2_t ok0 = vandq_u64(vandq_u64(vcgeq_f64(sq0, vdbl_min), vcltq_f64(sq0, vinf)), vcgtq_f64(sq0, thr0));
			uint64x2_t ok1 = vandq_u64(vandq_u64(vcgeq_f64(sq1, vdbl_min), vcltq_f64(sq1, vinf)), vcgtq_f64(sq1, thr1));
			uint64x2_t ok = vandq_u64(ok0, ok1);
			if ((vgetq_lane_u64(ok, 0) & vgetq_lane_u64(ok, 1)) == 0)
				return resolve_collisions_scalar(B, n, ev, limited);
		}
#endif
		for (; j < m; j++) {
			double dx = A->px[j] - A->px[i], dy = A->py[j] - A->py[i], dz = A->pz[j] - A->pz[i];
			double sq = dx * dx + dy * dy + dz * dz;
			double cs = A->c_rad[i] + A->c_rad[j];
			if (!(sq >= DBL_MIN && isfinite(sq) && sq > cs * cs * 1.000001))
				return resolve_collisions_scalar(B, n, ev, limited);
		}
	}
	return 0;
}

void astrarium_nbody(double *A) {
	if (!kernel_count(A[1]) || !kernel_count(A[5])) return;
	int n = (int)A[1];
	if (NB_HDR + (STRIDE + 3LL) * n != A[0]) return;
	double remaining = A[2], requested = A[9], max_step = A[3], gw = A[4];
	int secular = A[10] != 0.0;
	int guard = (int)A[5];
	double stepped = A[6];
	int events = 0;
	double *B = A + NB_HDR;
	double *ev = A + NB_HDR + n * STRIDE;

	Scratch stack_S[NB_STACK_N];
	_Alignas(64) double stack_d[13 * NB_STACK_N];
	int stack_i[NB_STACK_N];
	unsigned char stack_u[NB_STACK_N];

	Scratch *S = NULL;
	double *heap_d = NULL;
	int *heap_i = NULL;
	unsigned char *heap_u = NULL;
	NbSoA soa;
	int alloc_n = n > 0 ? n : 1;
	double *soa_d = NULL;
	if (alloc_n <= NB_STACK_N) {
		S = stack_S;
		memset(S, 0, sizeof(Scratch) * (size_t)alloc_n);
		soa_d = stack_d;
		soa.orig = stack_i;
		soa.isbh = stack_u;
	} else {
		S = (Scratch *)calloc((size_t)alloc_n, sizeof(Scratch));
		heap_d = (double *)malloc(sizeof(double) * 13 * (size_t)alloc_n);
		heap_i = (int *)malloc(sizeof(int) * (size_t)alloc_n);
		heap_u = (unsigned char *)malloc((size_t)alloc_n);
		soa_d = heap_d;
		soa.orig = heap_i;
		soa.isbh = heap_u;
	}
	if (soa_d) {
		double *p = soa_d;
		soa.px = p; p += alloc_n; soa.py = p; p += alloc_n; soa.pz = p; p += alloc_n;
		soa.vx = p; p += alloc_n; soa.vy = p; p += alloc_n; soa.vz = p; p += alloc_n;
		soa.mass = p; p += alloc_n; soa.soft = p; p += alloc_n; soa.soft2 = p; p += alloc_n;
		soa.ax = p; p += alloc_n; soa.ay = p; p += alloc_n; soa.az = p; p += alloc_n;
		soa.c_rad = p;
	}
	int limited = (!S || (alloc_n > NB_STACK_N && (!heap_d || !heap_i || !heap_u)));
	if (!isfinite(remaining) || !isfinite(requested) || !isfinite(stepped) || !isfinite(max_step) || !isfinite(gw) || max_step <= 0.0 || !finite_state(B, n)) limited = 1;
	if (!limited && remaining > 0.0 && guard < STEP_GUARD) events = resolve_collisions(B, n, ev, &limited, &soa);
	while (!limited && events == 0 && remaining > 0.0 && guard < STEP_GUARD) {
		double h = jmin(jmin(remaining, requested - stepped), dynamic_step(B, n, max_step, &soa));
		if (!isfinite(h) || h <= 0.0 || !isfinite(stepped + h) || stepped + h <= stepped) { limited = 1; break; }
		if (!integrate(B, n, h, S, &soa)) { limited = 1; break; }
		if (gw != 0.0) apply_gw(B, n, h, gw);
		if (!finite_state(B, n)) { restore_step(B, n, S); limited = 1; break; }
		if (secular) apply_secular(B, n, h);
		guard++;
		stepped += h;
		remaining = jmin(remaining - h, requested - stepped);
		events = resolve_collisions(B, n, ev, &limited, &soa);
	}
	if (alloc_n > NB_STACK_N) { free(S); free(heap_d); free(heap_i); free(heap_u); }
	A[2] = remaining; A[5] = (double)guard; A[6] = stepped; A[7] = (double)events; A[8] = (double)limited;
}

static double energy_scaled_product(const double *factors, int nf, const double *divisors, int nd) {
	double mantissa = 1.0;
	int exponent = 0;
	for (int k = 0; k < nf + nd; k++) {
		int divide = k >= nf;
		double value = divide ? divisors[k - nf] : factors[k];
		if (!isfinite(value) || value <= 0.0) return NAN;
		int shift;
		value = frexp(value, &shift) * 2.0;
		shift--;
		while (value < 1.0) { value *= 2.0; shift--; }
		while (value >= 2.0) { value *= 0.5; shift++; }
		if (divide) { mantissa /= value; exponent -= shift; }
		else { mantissa *= value; exponent += shift; }
	}
	while (mantissa < 1.0) { mantissa *= 2.0; exponent--; }
	while (mantissa >= 2.0) { mantissa *= 0.5; exponent++; }
	if (exponent > 1023 || exponent < -1075) return NAN;
	double result = scalbn(mantissa, exponent);
	return (isfinite(result) && result > 0.0) ? result : NAN;
}

static double energy_softened_dist(double r, double sa, double sb) {
	double scale = jmax(r, jmax(fabs(sa), fabs(sb)));
	if (!isfinite(scale)) return NAN;
	double rs = r / scale, s1 = sa / scale, s2 = sb / scale;
	return scale * NB_SQRT(rs * rs + 0.5 * (s1 * s1 + s2 * s2));
}

/* Derive.total_energy + Physics.eih_energy, operation for operation over live bodies.
 * Buffer: [0] length, [1] n, [2] post_newtonian, [3] energy (out), then 9 doubles/body:
 * px, py, pz, vx, vy, vz, mass, soft, is_bh. */
void astrarium_nbody_energy(double *A) {
	if (!kernel_count(A[1])) return;
	int n = (int)A[1];
	if (NB_EN_HDR + 9LL * n != A[0]) return;
	int pn = A[2] != 0.0;
	const double *B = A + NB_EN_HDR;

	double stack_d[8 * NB_STACK_N];
	unsigned char stack_u[2 * NB_STACK_N];
	double *heap_d = NULL;
	unsigned char *heap_u = NULL;
	int alloc_n = n > 0 ? n : 1;
	double *buf_d = stack_d;
	unsigned char *buf_u = stack_u;
	if (alloc_n > NB_STACK_N) {
		heap_d = (double *)malloc(sizeof(double) * 8 * (size_t)alloc_n);
		heap_u = (unsigned char *)malloc(2 * (size_t)alloc_n);
		if (!heap_d || !heap_u) { free(heap_d); free(heap_u); A[3] = NAN; return; }
		buf_d = heap_d;
		buf_u = heap_u;
	}
	double *px = buf_d, *py = px + alloc_n, *pz = py + alloc_n;
	double *vx = pz + alloc_n, *vy = vx + alloc_n, *vz = vy + alloc_n;
	double *mass = vz + alloc_n, *soft = mass + alloc_n;
	unsigned char *hole = buf_u, *ok = hole + alloc_n;

	for (int k = 0; k < n; k++) {
		const double *b = B + k * 9;
		px[k] = b[0]; py[k] = b[1]; pz[k] = b[2];
		vx[k] = b[3]; vy[k] = b[4]; vz[k] = b[5];
		mass[k] = b[6]; soft[k] = b[7];
		hole[k] = b[8] != 0.0 ? 1 : 0;
	}

	double E = 0.0;
	for (int i = 0; i < n; i++) {
		double mi = mass[i];
		if (!isfinite(mi) || mi <= 0.0 || !isfinite(px[i]) || !isfinite(py[i]) || !isfinite(pz[i])
			|| !isfinite(vx[i]) || !isfinite(vy[i]) || !isfinite(vz[i])) { E = NAN; goto done; }
		double speed_sq = vx[i] * vx[i] + vy[i] * vy[i] + vz[i] * vz[i];
		double half_mass = 0.5 * mi;
		double kinetic = half_mass * speed_sq;
		double speed_scale = jmax(fabs(vx[i]), jmax(fabs(vy[i]), fabs(vz[i])));
		if (speed_scale > 0.0 && (!isfinite(kinetic) || kinetic == 0.0 || speed_sq < DBL_MIN || half_mass < DBL_MIN)) {
			double ux = vx[i] / speed_scale, uy = vy[i] / speed_scale, uz = vz[i] / speed_scale;
			double facs[5] = { 0.5, mi, speed_scale, speed_scale, ux * ux + uy * uy + uz * uz };
			kinetic = energy_scaled_product(facs, 5, NULL, 0);
		}
		E += kinetic;
		double weighted_mass = G * mi;
		double pxi = px[i], pyi = py[i], pzi = pz[i], si = soft[i];
		int hi = hole[i];
		for (int j = i + 1; j < n; j++) {
			double sx = pxi - px[j], sy = pyi - py[j], sz = pzi - pz[j];
			double sq = sx * sx + sy * sy + sz * sz;
			double r = (isfinite(sq) && sq >= DBL_MIN) ? NB_SQRT(sq) : distance_xyz(sx, sy, sz);
			int softened = (hi == 0 && hole[j] == 0);
			double denom = softened ? NB_SQRT(r * r + 0.5 * (si * si + soft[j] * soft[j])) : r;
			if (softened && (!isfinite(denom) || denom * denom < DBL_MIN)) {
				denom = energy_softened_dist(r, si, soft[j]);
			}
			if (denom == 0.0) { E = -INFINITY; goto done; }
			if (!isfinite(denom)) { E = NAN; goto done; }
			double numerator = weighted_mass * mass[j];
			double potential = numerator / denom;
			if (!isfinite(potential) || potential == 0.0 || numerator < DBL_MIN || weighted_mass < DBL_MIN) {
				double facs[3] = { G, mi, mass[j] };
				potential = energy_scaled_product(facs, 3, &denom, 1);
			}
			E -= potential;
		}
	}

	if (pn) {
		double *phi = soft; /* soft is no longer needed; reuse for 1PN potential */
		for (int k = 0; k < n; k++) ok[k] = (hole[k] != 0 || soft[k] == 0.0) ? 1 : 0;
		double limit = PN_LIMIT * C_LIGHT * C_LIGHT;
		for (int i = 0; i < n; i++) {
			for (int j = i + 1; j < n; j++) {
				if (ok[i] == 0) break;
				if (ok[j] == 0) continue;
				double dx = px[j] - px[i], dy = py[j] - py[i], dz = pz[j] - pz[i];
				double sq = dx * dx + dy * dy + dz * dz;
				double r = (isfinite(sq) && sq >= DBL_MIN) ? NB_SQRT(sq) : distance_xyz(dx, dy, dz);
				if (!(G * (mass[i] + mass[j]) / r < limit)) { ok[i] = 0; ok[j] = 0; }
			}
		}
		for (int i = 0; i < n; i++) {
			phi[i] = 0.0;
			if (ok[i] == 0) continue;
			double sum = 0.0;
			double pxi = px[i], pyi = py[i], pzi = pz[i];
			for (int l = 0; l < n; l++) {
				if (l == i || ok[l] == 0) continue;
				double dx = px[l] - pxi, dy = py[l] - pyi, dz = pz[l] - pzi;
				double sq = dx * dx + dy * dy + dz * dz;
				double r = (isfinite(sq) && sq >= DBL_MIN) ? NB_SQRT(sq) : distance_xyz(dx, dy, dz);
				sum += G * mass[l] / r;
			}
			phi[i] = sum;
		}
		double e1 = 0.0;
		for (int i = 0; i < n; i++) {
			if (ok[i] == 0) continue;
			double vxi = vx[i], vyi = vy[i], vzi = vz[i];
			double vi2 = vxi * vxi + vyi * vyi + vzi * vzi;
			e1 += 0.375 * mass[i] * vi2 * vi2 + 0.5 * mass[i] * phi[i] * phi[i];
			double pxi = px[i], pyi = py[i], pzi = pz[i], mi = mass[i];
			for (int j = 0; j < n; j++) {
				if (j == i || ok[j] == 0) continue;
				double dx = px[j] - pxi, dy = py[j] - pyi, dz = pz[j] - pzi;
				double sq = dx * dx + dy * dy + dz * dz;
				double r = (isfinite(sq) && sq >= DBL_MIN) ? NB_SQRT(sq) : distance_xyz(dx, dy, dz);
				double nva = (dx * vxi + dy * vyi + dz * vzi) / r;
				double nvb = (dx * vx[j] + dy * vy[j] + dz * vz[j]) / r;
				e1 += G * mi * mass[j] / (2.0 * r) * (3.0 * vi2 - 3.5 * (vxi * vx[j] + vyi * vy[j] + vzi * vz[j]) - 0.5 * nva * nvb);
			}
		}
		double val = e1 / (C_LIGHT * C_LIGHT);
		E += isfinite(val) ? val : 0.0;
	}

done:
	if (alloc_n > NB_STACK_N) { free(heap_d); free(heap_u); }
	A[3] = E;
	A[0] = 0.0;
}
