#include <stdint.h>
#include <stdlib.h>
#include <string.h>
#include <stdatomic.h>
#include "kernels.h"
#include "workers.h"

/* Galactic tracers (sim/galaxy/gal_tracers.gd is the GDScript twin; the two
 * must stay bit-identical, so every expression keeps its order there).
 * Massless particles in a static axisymmetric potential plus rotating patterns,
 * drift–kick–drift at a fixed step, each tracer taking all k steps in turn.
 * Buffer: [0] length, [1] n, [2] k, [3] dt, [4] t_start, [5] patterns, [6] table
 * size, [7] steps taken so far, [8..20] the axisymmetric kernel (GalPotential.Kernel),
 * then 12 per pattern,
 * the bulge table and its derivative, positions, velocities and work, n each ×3,
 * ×3 and ×1. Work accumulates ∫∂Φ/∂t dt, so E − W is each tracer's invariant. */
#define TR_AXIS 8
#define TR_PSTRIDE 12
#define TR_TERMS 6
#define TR_PARALLEL_MIN 4096
#define TR_CHUNK 128

static inline double log_cosh(double x, double ln2) {
	double a = fabs(x);
	return a + log(1.0 + exp(-2.0 * a)) - ln2;
}

/* Dehnen's (2000) growth factor and its rate. */
static double tr_growth(const double *P, double t) {
	double t0 = P[4], tg = P[5];
	if (t <= t0) return 0.0;
	if (t >= t0 + tg) return 1.0;
	double xi = 2.0 * (t - t0) / tg - 1.0;
	return 3.0 / 16.0 * pow(xi, 5.0) - 5.0 / 8.0 * pow(xi, 3.0) + 15.0 / 16.0 * xi + 0.5;
}

static double tr_growth_rate(const double *P, double t) {
	double t0 = P[4], tg = P[5];
	if (t <= t0 || t >= t0 + tg) return 0.0;
	double xi = 2.0 * (t - t0) / tg - 1.0;
	return (15.0 / 16.0 * pow(xi, 4.0) - 15.0 / 8.0 * xi * xi + 15.0 / 16.0) * 2.0 / tg;
}

typedef struct {
	double *data;
	const double *growth;
	double ln2;
	int n;
	atomic_int next;
} TracerCtx;

static void tr_integrate_range(double *A, const double *G, double ln2, int start, int end) {
	int n = (int)A[1], k = (int)A[2], np = (int)A[5], tn = (int)A[6];
	double dt = A[3], h = dt * 0.5;
	const double *X = A + TR_AXIS;
	double mn_gm = X[0], mn_a = X[1], mn_b2 = X[2];
	double s1_gm = X[3], s1_a = X[4], s2_gm = X[6], s2_a = X[7];
	int s1_nfw = X[5] != 0.0, s2_nfw = X[8] != 0.0;
	double th = X[9], tr0 = X[10], tgm = X[11], talpha = X[12];
	const double *tb = A + TR_PAT + TR_PSTRIDE * np;
	const double *td = tb + tn;
	double *pos = (double *)(td + tn);
	double *vel = pos + 3 * n;
	double *work = vel + 3 * n;
	int has_tab = tn > 0;
	double pow_exp = 3.0 - talpha;
	for (int i = start; i < end; i++) {
		int c = i * 3;
		double x = pos[c], y = pos[c + 1], z = pos[c + 2];
		double vx = vel[c], vy = vel[c + 1], vz = vel[c + 2];
		double w = work[i];
		for (int s = 0; s < k; s++) {
			x += vx * h; y += vy * h; z += vz * h;
			double ax = 0.0, ay = 0.0, az = 0.0;
			if (mn_gm != 0.0) {
				double zb = KERNEL_SQRT(y * y + mn_b2);
				double sa = mn_a + zb;
				double d = x * x + z * z + sa * sa;
				double f = -mn_gm / (d * KERNEL_SQRT(d));
				ax += f * x; ay += f * y * sa / zb; az += f * z;
			}
			double r2 = x * x + y * y + z * z;
			double r = KERNEL_SQRT(r2);
			double m = 0.0;
			if (s1_gm != 0.0) {
				double q = r / s1_a;
				if (s1_nfw) m += q > 1e-4 ? s1_gm * (log(1.0 + q) - q / (1.0 + q)) : s1_gm * q * q * (0.5 - q * 2.0 / 3.0);
				else m += s1_gm * r2 / ((r + s1_a) * (r + s1_a));
			}
			if (s2_gm != 0.0) {
				double q = r / s2_a;
				if (s2_nfw) m += q > 1e-4 ? s2_gm * (log(1.0 + q) - q / (1.0 + q)) : s2_gm * q * q * (0.5 - q * 2.0 / 3.0);
				else m += s2_gm * r2 / ((r + s2_a) * (r + s2_a));
			}
			if (has_tab) {
				if (r <= tr0) {
					m += tb[0] * pow(r / tr0, pow_exp);
				} else {
					double u = log(r / tr0) / th;
					if (!(u >= 0.0)) {
						m += tb[0];
					} else if (u >= (double)(tn - 1)) {
						m += tgm;
					} else {
						int j = (int)u;
						double ww = u - (double)j;
						double w2 = ww * ww;
						double w3 = w2 * ww;
						m += (2.0 * w3 - 3.0 * w2 + 1.0) * tb[j] + (w3 - 2.0 * w2 + ww) * th * td[j]
							+ (-2.0 * w3 + 3.0 * w2) * tb[j + 1] + (w3 - w2) * th * td[j + 1];
					}
				}
			}
			if (r > 0.0) {
				double g = -m / (r2 * r);
				ax += g * x; ay += g * y; az += g * z;
			}
			double dphidt = 0.0;
			for (int j = 0; j < np; j++) {
				const double *P = A + TR_PAT + TR_PSTRIDE * j;
				const double *gg = G + ((size_t)s * np + j) * TR_TERMS;
				double gs = gg[0];
				if (gs == 0.0 && gg[1] == 0.0) continue;
				if (P[0] == 0.0) {
					/* Dehnen bar: Φ = A Q h(r), Q = (x² − z²) cos 2φb + 2xz sin 2φb, h = g(r)/r². */
					if (r < 1e-9) continue;
					double rb = P[6], rb3 = gg[4], c2 = gg[2], s2 = gg[3];
					double Q = (x * x - z * z) * c2 + 2.0 * x * z * s2;
					double hh, dh;
					if (r >= rb) { hh = -rb3 / (r2 * r2 * r); dh = 5.0 * rb3 / (r2 * r2 * r2); }
					else { hh = r / rb3 - 2.0 / r2; dh = 1.0 / rb3 + 4.0 / (r2 * r); }
					double Ab = gs * P[3];
					double radial = Ab * Q * dh / r;
					ax -= Ab * hh * (2.0 * x * c2 + 2.0 * z * s2) + radial * x;
					ay -= radial * y;
					az -= Ab * hh * (-2.0 * z * c2 + 2.0 * x * s2) + radial * z;
					double full = P[3] * Q * hh;
					double dfull = P[3] * hh * -2.0 * (2.0 * x * z * c2 - (x * x - z * z) * s2);
					dphidt += gg[1] * full - gs * P[1] * dfull;
				} else {
					/* Cox & Gómez spiral, one term. */
					double R2 = x * x + z * z;
					double R = KERNEL_SQRT(R2);
					if (R < 1e-6) continue;
					double nn = P[6], sa = gg[4], ta = gg[5], r0 = P[8], rs = P[9], H = P[10];
					double K = nn / (R * sa);
					double dK = -K / R;
					double q = K * H;
					double dq = dK * H;
					double B = q * (1.0 + 0.4 * q);
					double dB = dq * (1.0 + 0.8 * q);
					double den = 1.0 + 0.3 * q;
					double D = (1.0 + q + 0.3 * q * q) / den;
					double dD = ((1.0 + 0.6 * q) * den - 0.3 * (1.0 + q + 0.3 * q * q)) / (den * den) * dq;
					double gam = nn * (atan2(z, x) - gg[2] + log(R / r0) / ta);
					double xx = K * y / B;
					double lc = log_cosh(xx, ln2);
					double thx = tanh(xx);
					double S = exp(-B * lc);
					double f = exp(-(R - r0) / rs) / (K * D);
					double As = gs * P[3];
					double cg = cos(gam), sg = sin(gam);
					double df_f = -1.0 / rs - dK / K - dD / D;
					double dS_S = -dB * lc - thx * y * (dK - K * dB / B);
					double g_R = nn / (R * ta);
					double dPhi_dR = -As * f * S * (df_f * cg - g_R * sg + dS_S * cg);
					double dPhi_dphi = As * f * nn * sg * S;
					double dPhi_dy = As * f * cg * S * K * thx;
					ax -= dPhi_dR * x / R - dPhi_dphi * z / R2;
					ay -= dPhi_dy;
					az -= dPhi_dR * z / R + dPhi_dphi * x / R2;
					double full = -P[3] * f * cg * S;
					double dfull = P[3] * f * nn * sg * S;
					dphidt += gg[1] * full - gs * P[1] * dfull;
				}
			}
			w += dphidt * dt;
			vx += ax * dt; vy += ay * dt; vz += az * dt;
			x += vx * h; y += vy * h; z += vz * h;
		}
		pos[c] = x; pos[c + 1] = y; pos[c + 2] = z;
		vel[c] = vx; vel[c + 1] = vy; vel[c + 2] = vz;
		work[i] = w;
	}
}

static void tr_worker(void *arg, size_t wid) {
	(void)wid;
	TracerCtx *C = (TracerCtx *)arg;
	for (;;) {
		int lo = atomic_fetch_add_explicit(&C->next, TR_CHUNK, memory_order_relaxed);
		if (lo >= C->n) break;
		int hi = lo + TR_CHUNK;
		if (hi > C->n) hi = C->n;
		tr_integrate_range(C->data, C->growth, C->ln2, lo, hi);
	}
}

void astrarium_galaxy_tracers(double *A) {
	if (!kernel_count(A[1]) || !kernel_count(A[2]) || !kernel_count(A[5]) || !kernel_count(A[6])) return;
	int n = (int)A[1], k = (int)A[2], np = (int)A[5], tn = (int)A[6];
	/* The buffer is exactly its header's counts long, or nothing is touched. */
	long long need = TR_PAT + (long long)TR_PSTRIDE * np + 2LL * tn + 7LL * n;
	if (need != A[0]) return;
	double dt = A[3], t_start = A[4];
	/* A step's time from its index, so it does not depend on how steps are batched. */
	double steps0 = A[7];
	/* Share the pattern's phase, growth and shape terms across all tracers. */
	size_t per_step = (size_t)np * TR_TERMS;
	if (per_step != 0 && (size_t)k > (SIZE_MAX / sizeof(double) - 1) / per_step) {
		A[2] = -1.0;
		return;
	}
	double stack_G[256];
	size_t need_G = (size_t)k * per_step + 1;
	double *G = need_G <= 256 ? stack_G : (double *)calloc(need_G, sizeof(double));
	if (!G) { A[2] = -1.0; return; }
	if (G == stack_G) memset(stack_G, 0, need_G * sizeof(double));
	for (int s = 0; s < k; s++) {
		double tm = t_start + (steps0 + (double)s + 0.5) * dt;
		for (int j = 0; j < np; j++) {
			const double *P = A + TR_PAT + TR_PSTRIDE * j;
			double ang = P[2] + P[1] * tm;
			double *g = G + ((size_t)s * np + j) * TR_TERMS;
			g[0] = tr_growth(P, tm);
			g[1] = tr_growth_rate(P, tm);
			if (P[0] == 0.0) {
				g[2] = cos(2.0 * ang);
				g[3] = sin(2.0 * ang);
				g[4] = P[6] * P[6] * P[6];
			} else {
				g[2] = ang;
				g[4] = sin(P[7]);
				g[5] = tan(P[7]);
			}
		}
	}
	double ln2 = log(2.0);
	int threads = 1;
	if (n >= 128 && (double)n * k * (np + 1.0) >= TR_PARALLEL_MIN) {
		threads = worker_cores();
		if (threads > WORKER_POOL_MAX) threads = WORKER_POOL_MAX;
		int max_chunks = (n + TR_CHUNK - 1) / TR_CHUNK;
		if (threads > max_chunks) threads = max_chunks;
		if (threads < 1) threads = 1;
	}
	if (threads <= 1) {
		tr_integrate_range(A, G, ln2, 0, n);
	} else {
		TracerCtx ctx = { .data = A, .growth = G, .ln2 = ln2, .n = n };
		atomic_init(&ctx.next, 0);
		worker_parallel_for(threads, tr_worker, &ctx);
	}
	if (G != stack_G) free(G);
}
