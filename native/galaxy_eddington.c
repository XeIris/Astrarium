#include <limits.h>
#include <stdlib.h>
#include <stdatomic.h>
#include "kernels.h"
#include "workers.h"
#ifdef __aarch64__
#include <arm_neon.h>
#endif

/* GalEddington builds the potential in GDScript. Here the input is length, grid
 * count, speed row count, speed samples per row, then psi, dρ/dψ, row psi.
 * The output follows those inputs: f at each grid point and a CDF per row. */
static inline double distribution_at(double e, const double *psi, const double *f, int n) {
	if (e <= psi[n - 1]) return 0.0;
	if (e >= psi[0]) return f[0];
	int lo = 0, hi = n - 1;
	while (hi - lo > 1) {
		int mid = (lo + hi) >> 1;
		if (psi[mid] > e) lo = mid;
		else hi = mid;
	}
	double w = (e - psi[hi]) / (psi[lo] - psi[hi]);
	return f[hi] + w * (f[lo] - f[hi]);
}

typedef struct {
	const double *psi, *g2;
	double *integral;
	int n;
	atomic_int next;
} EddIntCtx;

static void edd_int_worker(void *arg, size_t wid) {
	(void)wid;
	EddIntCtx *C = (EddIntCtx *)arg;
	const double *psi = C->psi, *g2 = C->g2;
	int n = C->n;
	for (;;) {
		int k = atomic_fetch_add_explicit(&C->next, 1, memory_order_relaxed);
		if (k >= n) break;
		double e = psi[k];
		double sum = 0.0;
		int j = k;
		double d_cur = e - psi[j];
		double s_cur = KERNEL_SQRT(d_cur > 0.0 ? d_cur : 0.0);
#ifdef __aarch64__
		float64x2_t ve = vdupq_n_f64(e), vzero = vdupq_n_f64(0.0);
		float64x2_t prev_s = vdupq_n_f64(s_cur);
		for (; j + 2 <= n - 1; j += 2) {
			float64x2_t p1 = vld1q_f64(psi + j + 1);
			float64x2_t s1 = vsqrtq_f64(vmaxnmq_f64(vsubq_f64(ve, p1), vzero));
			float64x2_t s0 = vextq_f64(prev_s, s1, 1);
			prev_s = s1;
			float64x2_t term = vmulq_f64(vld1q_f64(g2 + j), vsubq_f64(s1, s0));
			sum += vgetq_lane_f64(term, 0);
			sum += vgetq_lane_f64(term, 1);
		}
		s_cur = vgetq_lane_f64(prev_s, 1);
#endif
		for (; j < n - 1; j++) {
			double d1 = e - psi[j + 1];
			double s1 = KERNEL_SQRT(d1 > 0.0 ? d1 : 0.0);
			sum += g2[j] * (s1 - s_cur);
			s_cur = s1;
		}
		C->integral[k] = sum;
	}
}

typedef struct {
	const double *psi, *f, *row_psi;
	double *cdf;
	int n, rows, samples;
	atomic_int next;
} EddCdfCtx;

static void edd_cdf_worker(void *arg, size_t wid) {
	(void)wid;
	EddCdfCtx *C = (EddCdfCtx *)arg;
	const double *psi = C->psi, *f = C->f, *row_psi = C->row_psi;
	int n = C->n, rows = C->rows, samples = C->samples;
	for (;;) {
		int j = atomic_fetch_add_explicit(&C->next, 1, memory_order_relaxed);
		if (j >= rows) break;
		double *row = C->cdf + (size_t)j * (size_t)samples;
		double acc = 0.0, prev = 0.0;
		row[0] = 0.0;
		for (int q = 1; q < samples; q++) {
			double u = (double)q / (samples - 1);
			double p = u * u * distribution_at(row_psi[j] * (1.0 - u * u), psi, f, n);
			acc += 0.5 * (p + prev) / (samples - 1);
			prev = p;
			row[q] = acc;
		}
		double norm = acc > 1e-300 ? acc : 1e-300;
		for (int q = 0; q < samples; q++) row[q] /= norm;
	}
}

void astrarium_galaxy_eddington(double *state) {
	if (!(state[1] >= 2 && state[1] <= state[0] && state[2] >= 1 && state[2] <= state[0]
		&& state[3] >= 2 && state[3] <= state[0])) return;
	int n = (int)state[1], rows = (int)state[2], samples = (int)state[3];
	if (n != state[1] || rows != state[2] || samples != state[3]) return;
	long long length = EDD_HDR + 3LL * n + rows + (long long)rows * samples;
	if (length > INT_MAX || length != state[0]) return;
	const double *psi = state + EDD_HDR;
	const double *drho = psi + n;
	const double *row_psi = drho + n;
	double *f = state + EDD_HDR + 2 * n + rows;
	double *cdf = f + n;
	double *integral = (double *)malloc((size_t)n * 2 * sizeof(double));
	if (!integral) return;
	double *g2 = integral + n;
	for (int j = 0; j < n - 1; j++) {
		double g = 0.5 * (drho[j] + drho[j + 1]);
		g2[j] = g * 2.0;
	}

	int nt = worker_cores();
	if (nt > WORKER_POOL_MAX) nt = WORKER_POOL_MAX;
	if (nt < 1) nt = 1;
	EddIntCtx ictx = { .psi = psi, .g2 = g2, .integral = integral, .n = n };
	atomic_init(&ictx.next, 0);
	worker_parallel_for(n >= 128 ? (nt < n ? nt : n) : 1, edd_int_worker, &ictx);

	for (int k = 0; k < n; k++) {
		int lo = k > 0 ? k - 1 : 0;
		int hi = k < n - 1 ? k + 1 : n - 1;
		f[k] = jmax((integral[lo] - integral[hi]) / (psi[lo] - psi[hi]), 0.0);
	}
	free(integral);

	EddCdfCtx cctx = { .psi = psi, .f = f, .row_psi = row_psi, .cdf = cdf, .n = n, .rows = rows, .samples = samples };
	atomic_init(&cctx.next, 0);
	worker_parallel_for((long long)rows * samples >= 2048 ? (nt < rows ? nt : rows) : 1, edd_cdf_worker, &cctx);
	state[0] = 0.0;
}
