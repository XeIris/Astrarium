/* Multithreaded 2D radix-2 FFT bandpass filter and normalization for GalISM._channel
 * (sim/galaxy/gal_ism.gd is the GDScript twin; same butterfly and summation order for
 * bit-for-bit parity).
 * Buffer: [0] length, [1] N (power of 2), [2] band_lo, [3] band_hi, then N*N doubles of re. */
#include <math.h>
#include <stdlib.h>
#include <string.h>
#include <stdatomic.h>
#include "kernels.h"
#include "workers.h"

static const double ISM_TAU = 6.283185307179586476925286766559;

typedef struct {
	double *re, *im;
	const int *swaps;
	const double *rr, *ir;
	int n, nswaps, axis;
	atomic_int next;
} IsmFftCtx;

static void ism_fft1(double *re, double *im, int n, int base, int stride,
		const int *swaps, int nswaps, const double *rr, const double *ir) {
	for (int i = 0; i < nswaps; i += 2) {
		int a = base + swaps[i] * stride;
		int b = base + swaps[i + 1] * stride;
		double t = re[a]; re[a] = re[b]; re[b] = t;
		t = im[a]; im[a] = im[b]; im[b] = t;
	}
	for (int size = 2; size <= n; size <<= 1) {
		int half = size >> 1;
		int dist = half * stride;
		int step = size * stride;
		int end = base + n * stride;
		for (int k = 0; k < half; k++) {
			double c = rr[half - 1 + k];
			double s = ir[half - 1 + k];
			for (int a = base + k * stride; a < end; a += step) {
				int b = a + dist;
				double tr = re[b] * c - im[b] * s;
				double ti = re[b] * s + im[b] * c;
				re[b] = re[a] - tr; im[b] = im[a] - ti;
				re[a] += tr; im[a] += ti;
			}
		}
	}
}

static void ism_fft_worker(void *arg, size_t wid) {
	(void)wid;
	IsmFftCtx *C = (IsmFftCtx *)arg;
	int n = C->n;
	int stride = C->axis == 0 ? 1 : n;
	for (;;) {
		int lo = atomic_fetch_add_explicit(&C->next, 16, memory_order_relaxed);
		if (lo >= n) break;
		int hi = lo + 16;
		if (hi > n) hi = n;
		for (int i = lo; i < hi; i++) {
			int base = C->axis == 0 ? i * n : i;
			ism_fft1(C->re, C->im, n, base, stride, C->swaps, C->nswaps, C->rr, C->ir);
		}
	}
}

typedef struct {
	double *re, *im;
	int n;
	double band_lo, band_hi;
	atomic_int next;
} IsmBandCtx;

static void ism_band_worker(void *arg, size_t wid) {
	(void)wid;
	IsmBandCtx *C = (IsmBandCtx *)arg;
	int n = C->n;
	int half = n >> 1;
	double lo_b = C->band_lo, hi_b = C->band_hi;
	for (;;) {
		int y0 = atomic_fetch_add_explicit(&C->next, 16, memory_order_relaxed);
		if (y0 >= n) break;
		int y1 = y0 + 16;
		if (y1 > n) y1 = n;
		for (int y = y0; y < y1; y++) {
			int ky = y <= half ? y : y - n;
			int row = y * n;
			for (int x = 0; x < n; x++) {
				int kx = x <= half ? x : x - n;
				double k = KERNEL_SQRT((double)(kx * kx + ky * ky));
				double g = (k >= lo_b && k < hi_b) ? pow(k, -4.0 / 3.0) : 0.0;
				C->re[row + x] *= g;
				C->im[row + x] *= g;
			}
		}
	}
}

static void ism_fft2(double *re, double *im, int n, int inverse,
		const int *swaps, int nswaps, double *rr, double *ir, int nt) {
	double sign = inverse ? 1.0 : -1.0;
	int ri = 0;
	for (int size = 2; size <= n; size <<= 1) {
		for (int k = 0; k < (size >> 1); k++) {
			double angle = ISM_TAU * (double)k / (double)size;
			rr[ri] = cos(angle);
			ir[ri] = sign * sin(angle);
			ri++;
		}
	}
	IsmFftCtx ctx = { .re = re, .im = im, .swaps = swaps, .rr = rr, .ir = ir, .n = n, .nswaps = nswaps, .axis = 0 };
	for (int axis = 0; axis < 2; axis++) {
		ctx.axis = axis;
		atomic_init(&ctx.next, 0);
		worker_parallel_for(nt, ism_fft_worker, &ctx);
	}
}

void astrarium_ism_bandpass(double *A) {
	if (!kernel_count(A[1])) return;
	int n = (int)A[1];
	if (n < 2 || n > 4096 || (n & (n - 1)) != 0) return;
	long long m = (long long)n * (long long)n;
	if (ISM_HDR + m != A[0]) return;
	double band_lo = A[2], band_hi = A[3];
	double *re = A + ISM_HDR;

	double *im = (double *)calloc((size_t)m, sizeof(double));
	int *swaps = (int *)malloc(sizeof(int) * (size_t)(2 * n));
	double *rr = (double *)malloc(sizeof(double) * (size_t)(2 * n));
	if (!im || !swaps || !rr) { free(im); free(swaps); free(rr); return; }
	double *ir = rr + n;

	int nswaps = 0, j = 0;
	for (int i = 1; i < n; i++) {
		int bit = n >> 1;
		while (j & bit) { j ^= bit; bit >>= 1; }
		j |= bit;
		if (i < j) { swaps[nswaps++] = i; swaps[nswaps++] = j; }
	}

	int nt = worker_cores();
	if (nt > WORKER_POOL_MAX) nt = WORKER_POOL_MAX;
	int max_t = (n + 15) / 16;
	if (nt > max_t) nt = max_t;
	if (nt < 1) nt = 1;

	ism_fft2(re, im, n, 0, swaps, nswaps, rr, ir, nt);
	IsmBandCtx bctx = { .re = re, .im = im, .n = n, .band_lo = band_lo, .band_hi = band_hi };
	atomic_init(&bctx.next, 0);
	worker_parallel_for(nt, ism_band_worker, &bctx);
	ism_fft2(re, im, n, 1, swaps, nswaps, rr, ir, nt);

	/* Sequential mean and variance preserve exact summation order with GalISM._channel. */
	double mean = 0.0;
	for (long long i = 0; i < m; i++) mean += re[i];
	mean /= (double)m;
	double v = 0.0;
	for (long long i = 0; i < m; i++) {
		double d = re[i] - mean;
		v += d * d;
	}
	double sd = KERNEL_SQRT(v / (double)m);
	for (long long i = 0; i < m; i++) re[i] = (re[i] - mean) / sd;

	free(im);
	free(swaps);
	free(rr);
	A[0] = 0.0;
}
