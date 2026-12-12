/* CPU 2D inverse FFT for OceanField.snapshot (sim/surface/ocean_field.gd is the twin).
 * Preserves exact operation order and radix-2 butterfly order for bit-for-bit parity.
 * Buffer: [0] length, [1] nn (power of 2), [2] dk, [3] t, then nn*nn doubles each for
 * h0r, h0i, omega. Outputs dx, dz, hy in place over those three blocks. */
#include <math.h>
#include <stdlib.h>
#include <string.h>
#include "kernels.h"

static const double OC_TAU = 6.283185307179586476925286766559;

static inline int oc_signed(int i, int nn) {
	return i < (nn >> 1) ? i : i - nn;
}

static void oc_fft1(double *re, double *im, int nn, int off, int stride,
		const int *rev, const double *twr, const double *twi) {
	for (int i = 0; i < nn; i++) {
		int j = rev[i];
		if (j > i) {
			int a = off + i * stride;
			int b = off + j * stride;
			double t = re[a]; re[a] = re[b]; re[b] = t;
			t = im[a]; im[a] = im[b]; im[b] = t;
		}
	}
	for (int size = 2; size <= nn; size <<= 1) {
		int half = size >> 1;
		int step = nn / size;
		for (int s = 0; s < nn; s += size) {
			for (int k = 0; k < half; k++) {
				double wr = twr[k * step];
				double wi = twi[k * step];
				int a = off + (s + k) * stride;
				int b = a + half * stride;
				double xr = re[b] * wr - im[b] * wi;
				double xi = re[b] * wi + im[b] * wr;
				re[b] = re[a] - xr; im[b] = im[a] - xi;
				re[a] += xr; im[a] += xi;
			}
		}
	}
}

static void oc_ifft2(double *re, double *im, int nn, const unsigned char *live,
		const int *rev, const double *twr, const double *twi) {
	for (int row = 0; row < nn; row++) {
		if (live[row]) oc_fft1(re, im, nn, row * nn, 1, rev, twr, twi);
	}
	for (int col = 0; col < nn; col++) {
		oc_fft1(re, im, nn, col, nn, rev, twr, twi);
	}
}

void astrarium_ocean_snapshot(double *A) {
	if (!kernel_count(A[1])) return;
	int nn = (int)A[1];
	if (nn < 2 || nn > 2048 || (nn & (nn - 1)) != 0) return;
	long long m = (long long)nn * (long long)nn;
	if (OC_HDR + 3LL * m != A[0]) return;
	double dk = A[2], t = A[3];
	double *hr = A + OC_HDR;
	double *hi = hr + m;
	double *w = hi + m;

	double *ar = (double *)malloc(sizeof(double) * (size_t)(4 * m + nn));
	int *rev = (int *)malloc(sizeof(int) * (size_t)nn);
	unsigned char *live = (unsigned char *)calloc((size_t)nn, 1);
	if (!ar || !rev || !live) { free(ar); free(rev); free(live); return; }
	double *ai = ar + m;
	double *br = ai + m;
	double *bi = br + m;
	double *twr = bi + m;
	double *twi = twr + (nn >> 1);
	memset(bi, 0, sizeof(double) * (size_t)m);

	int bits = 0;
	while ((1 << bits) < nn) bits++;
	for (int i = 0; i < nn; i++) {
		int r = 0;
		for (int b = 0; b < bits; b++) {
			if (i & (1 << b)) r |= 1 << (bits - 1 - b);
		}
		rev[i] = r;
	}
	for (int k = 0; k < (nn >> 1); k++) {
		double ang = OC_TAU * (double)k / (double)nn;
		twr[k] = cos(ang);
		twi[k] = sin(ang);
	}

	for (int iz = 0; iz < nn; iz++) {
		double kz = dk * (double)oc_signed(iz, nn);
		int mz = (nn - iz) % nn;
		int row_live = 0;
		for (int ix = 0; ix < nn; ix++) {
			int i = iz * nn + ix;
			int j = mz * nn + (nn - ix) % nn;
			double p = hr[i], q = hi[i], pm = hr[j], qm = hi[j];
			if (p == 0.0 && q == 0.0 && pm == 0.0 && qm == 0.0) {
				ar[i] = 0.0; ai[i] = 0.0; br[i] = 0.0;
				continue;
			}
			row_live = 1;
			double ph = w[i] * t;
			double cs = cos(ph), sn = sin(ph);
			double Hr = p * cs + q * sn + pm * cs + qm * sn;
			double Hi = q * cs - p * sn + pm * sn - qm * cs;
			double kx = dk * (double)oc_signed(ix, nn);
			double k = KERNEL_SQRT(kx * kx + kz * kz);
			double ux = kx / k, uz = kz / k;
			ar[i] = -ux * Hi - uz * Hr;
			ai[i] = ux * Hr - uz * Hi;
			br[i] = Hr; bi[i] = Hi;
		}
		live[iz] = (unsigned char)row_live;
	}

	oc_ifft2(ar, ai, nn, live, rev, twr, twi);
	oc_ifft2(br, bi, nn, live, rev, twr, twi);

	memcpy(hr, ar, sizeof(double) * (size_t)m);
	memcpy(hi, ai, sizeof(double) * (size_t)m);
	memcpy(w, br, sizeof(double) * (size_t)m);

	free(ar);
	free(rev);
	free(live);
	A[0] = 0.0;
}
