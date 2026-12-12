/* Multi-threaded galaxy arm/dust/disc map baker: bit-identical twin of GalaxyVisual.bake_arms()
 * in sim/galaxy/gal_visual.gd (including _gather_light and _add_bar). Splits grid rows across
 * workers.h and writes IEEE-754 float32 RGB texels directly into the PackedFloat64Array byte
 * payload for zero-loop Image construction. */
#include <math.h>
#include <stdint.h>
#include <stdlib.h>
#include "kernels.h"
#include "workers.h"

#define GB_PI  3.14159265358979323846
#define GB_TAU 6.28318530717958647692
#define GB_BAR_ANNULUS 0.1

static inline double gb_smoothstep(double from, double to, double s) {
	if (from == to) return s <= from ? 0.0 : 1.0;
	double y = (s - from) / (to - from);
	if (y <= 0.0) return 0.0;
	if (y >= 1.0) return 1.0;
	return y * y * (3.0 - 2.0 * y);
}

typedef struct {
	int arm_n;
	double arm_half;
	double px;
	int arm_mirror;
	double arm_growth;
	double arm_rmin;
	double arm_rmax;
	int arm_turns;
	double arm_fade;
	double arm_rise_x;
	double arm_rise_y;
	double env_hr;
	double env_hole;
	int g_mode;
	int b_mode;
	double dust_ca;
	double dust_rm;
	double dust_ra;
	double dust_rbreak;
	double dust_sig_in;
	double dust_sig_out;
	double dust_share;
	double dust_outer_h;
	double b_p0, b_p1, b_p2, b_p3, b_p4;
	int thin_mode;
	int thin_has_a2;
	double thin_share;
	double thin_a2;
	double thin_a2r0;
	double thin_a2r1;
	double thin_p0;
	double thin_bol;
	int has_bar;
	double bar_a;
	double bar_q;
	double bar_cos;
	double bar_sin;
	double bar_want;
	int n_arms;
	int n_decay;
	int n_dust_discs;
	int n_lanes;
	int n_disc_discs;
	int n_thin_discs;
	int n_contrast;
	const double *arm_a;
	const double *arm_b;
	const double *arm_decay;
	const double *dust_discs;
	const double *lanes;
	const double *disc_discs;
	const double *thin_discs;
	const double *contrast;
	float *pix;
	int nthreads;
} GalBakeCtx;

static inline void gb_arm_radius(const GalBakeCtx *c, int i, double beta, double out[3]) {
	const double *A = &c->arm_a[i * 4];
	const double *B = &c->arm_b[i * 4];
	double b = kernel_clampd(beta, B[1], B[2]);
	double t = (b <= A[1]) ? A[2] : A[3];
	double R = A[0] * exp(-(b - A[1]) * t);
	double weight = 1.0;
	if (beta != b) {
		if (B[3] > 0.0) {
			t = B[3];
		} else {
			weight = exp(-0.5 * pow((beta - b) / c->arm_fade, 2.0));
		}
		R *= exp(-(beta - b) * t);
	}
	out[0] = R;
	out[1] = t;
	out[2] = weight;
}

static inline double gb_arm_beta_weight(const GalBakeCtx *c, int i, double R) {
	const double *A = &c->arm_a[i * 4];
	const double *B = &c->arm_b[i * 4];
	double beta = A[1] - log(R / A[0]) / (R >= A[0] ? A[2] : A[3]);
	double b = kernel_clampd(beta, B[1], B[2]);
	return exp(-0.5 * pow((beta - b) / c->arm_fade, 2.0));
}

static inline double gb_arm_presence(const GalBakeCtx *c, double R) {
	double w = 0.0;
	for (int i = 0; i < c->n_arms; i++) {
		w = jmax(w, gb_arm_beta_weight(c, i, R));
	}
	return w * gb_smoothstep(c->arm_rise_x, c->arm_rise_x + c->arm_rise_y, R);
}

static inline double gb_arms(const GalBakeCtx *c, double R, double phi, int sample_dust, double *aligned_dust) {
	double beta = phi - GB_PI;
	if (c->arm_mirror) beta = -beta;
	beta = beta - GB_TAU * floor((beta + GB_PI) / GB_TAU);
	double acc = 0.0;
	double dust_peak = 0.0;
	double dust_width = sample_dust ? c->dust_ca * jmax(R, 1.0) : 1.0;
	for (int i = 0; i < c->n_arms; i++) {
		double w = jmax(c->arm_b[i * 4 + 0] + c->arm_growth * (R - c->arm_a[i * 4 + 0]), 0.05);
		double best = 0.0;
		for (int k = -c->arm_turns; k <= c->arm_turns; k++) {
			double at[3];
			gb_arm_radius(c, i, beta + GB_TAU * (double)k, at);
			if (at[0] < c->arm_rmin || at[0] > c->arm_rmax) continue;
			double d = fabs(R - at[0]) * cos(atan(at[1]));
			best = jmax(best, at[2] * exp(-0.5 * d * d / (w * w)));
			if (sample_dust) {
				dust_peak = jmax(dust_peak, at[2] * exp(-d * d / (dust_width * dust_width)));
			}
		}
		if (i < c->n_decay) {
			best *= exp(-R / c->arm_decay[i]) * gb_smoothstep(c->arm_rise_x, c->arm_rise_x + c->arm_rise_y, R);
		}
		acc += best;
	}
	if (sample_dust) {
		double cut = R > c->dust_rm ? exp(-pow((R - c->dust_rm) / c->dust_ra, 2.0)) : 1.0;
		*aligned_dust = cut * dust_peak;
	}
	return acc;
}

static inline double gb_dust_arm(const GalBakeCtx *c, double R, double phi) {
	double cut = R > c->dust_rm ? exp(-pow((R - c->dust_rm) / c->dust_ra, 2.0)) : 1.0;
	double w = c->dust_ca * jmax(R, 1.0);
	double beta = phi - GB_PI;
	beta = beta - GB_TAU * floor((beta + GB_PI) / GB_TAU);
	double best = 0.0;
	for (int i = 0; i < c->n_arms; i++) {
		for (int k = -c->arm_turns; k <= c->arm_turns; k++) {
			double at[3];
			gb_arm_radius(c, i, beta + GB_TAU * (double)k, at);
			if (at[0] < c->arm_rmin || at[0] > c->arm_rmax) continue;
			double d = fabs(R - at[0]) * cos(atan(at[1]));
			best = jmax(best, at[2] * exp(-d * d / (w * w)));
		}
	}
	return cut * best;
}

static inline double gb_dust_surface(const GalBakeCtx *c, double R, double phi) {
	double ax = 0.0;
	for (int k = 0; k < c->n_dust_discs; k++) {
		const double *d = &c->dust_discs[k * 6];
		double c0 = d[0], c1 = d[1], rt = d[2], c3 = d[3], c4 = d[4], sigma0 = d[5];
		if (R < c0) continue;
		if (R < c1) ax += sigma0 * (R / c1 * (1.0 - c4) + c4);
		else if (R <= rt) ax += sigma0 * exp(-(R - c1) / c3);
		else if (k == c->n_dust_discs - 1) {
			ax += sigma0 * exp(-(rt - c1) / c3) * exp(-(R - rt) / c->dust_outer_h);
		}
	}
	if (c->n_lanes == 0 || R < 1e-3) return ax;
	double beta = phi - GB_PI;
	if (c->arm_mirror) beta = -beta;
	double sig = R <= c->dust_rbreak ? c->dust_sig_in : c->dust_sig_out;
	double rise = gb_smoothstep(c->arm_rise_x, c->arm_rise_x + c->arm_rise_y, R);
	double acc = 0.0;
	double mean = 0.0;
	double wmax = 0.0;
	double sqrt_tau = KERNEL_SQRT(GB_TAU);
	for (int i = 0; i < c->n_lanes; i++) {
		double w = gb_arm_beta_weight(c, i, R) * rise;
		if (w <= 0.0) continue;
		const double *ln = &c->lanes[i * 4];
		double lb = (R <= c->dust_rbreak)
			? (ln[1] - log(R / ln[0]) / ln[2])
			: (ln[1] - log(c->dust_rbreak / ln[0]) / ln[2] - log(R / c->dust_rbreak) / ln[3]);
		double d = beta - lb;
		d -= GB_TAU * floor((d + GB_PI) / GB_TAU);
		acc += w * exp(-0.5 * d * d / (sig * sig));
		mean += w * sig / sqrt_tau;
		wmax = jmax(wmax, w);
	}
	if (mean <= 1e-12) return ax;
	double f = c->dust_share * wmax;
	return ax * ((1.0 - f) + f * acc / mean);
}

static inline double gb_inman_shape(const double *d, double R) {
	if (R < d[0] || R > d[2]) return 0.0;
	if (R < d[1]) return R / d[1] * (1.0 - d[3]) + d[3];
	return exp(-(R - d[1]) / d[4]);
}

static inline double gb_inman_surface(const double *discs, int n_discs, double outer_h, double R) {
	double s = 0.0;
	for (int k = 0; k < n_discs; k++) {
		const double *d = &discs[k * 6];
		if (R <= d[2] || k < n_discs - 1) s += d[5] * gb_inman_shape(d, R);
		else s += d[5] * gb_inman_shape(d, d[2]) * exp(-(R - d[2]) / outer_h);
	}
	return s;
}

static inline double gb_spiral_plane(const GalBakeCtx *c, double R, double phi) {
	if (R < 1e-3) return 0.0;
	double gam = c->b_p0 * (phi - c->b_p1 + log(R / c->b_p2) / tan(c->b_p3));
	double window = gb_smoothstep(c->arm_half, 0.8 * c->arm_half, R);
	return exp(-(R - c->b_p2) / c->b_p4) * cos(gam) * window;
}

static inline double gb_envelope(const GalBakeCtx *c, double R) {
	if (R >= c->env_hole) return exp(-R / c->env_hr);
	double x = R / (2.0 * c->env_hole) - 0.5;
	return exp(-c->env_hole / c->env_hr) * exp(-x * x / 0.0625);
}

static inline double gb_contrast(const GalBakeCtx *c, double R) {
	if (R <= c->contrast[0]) return c->contrast[1];
	for (int k = 1; k < c->n_contrast; k++) {
		double r1 = c->contrast[k * 2];
		if (R <= r1) {
			double r0 = c->contrast[(k - 1) * 2];
			double v0 = c->contrast[(k - 1) * 2 + 1];
			double v1 = c->contrast[k * 2 + 1];
			double w = (R - r0) / (r1 - r0);
			/* Matches Godot Math::lerp(v0, v1, w) = v0 + (v1 - v0) * w. */
			return v0 + (v1 - v0) * w;
		}
	}
	return c->contrast[(c->n_contrast - 1) * 2 + 1];
}

static inline double gb_thin_surface(const GalBakeCtx *c, double R) {
	if (c->thin_mode == 1) return exp(-R / c->thin_p0) * c->thin_bol;
	return gb_inman_surface(c->thin_discs, c->n_thin_discs, c->thin_p0, R) * c->thin_bol;
}

static void gb_worker(void *vctx, size_t tid) {
	GalBakeCtx *c = (GalBakeCtx *)vctx;
	int n = c->arm_n;
	int j0 = (int)((size_t)n * tid / (size_t)c->nthreads);
	int j1 = (int)((size_t)n * (tid + 1) / (size_t)c->nthreads);
	int shared = (c->g_mode == 1);
	for (int j = j0; j < j1; j++) {
		double z = -c->arm_half + ((double)j + 0.5) * c->px;
		float *row = c->pix + (size_t)j * (size_t)n * 3u;
		for (int i = 0; i < n; i++) {
			double x = -c->arm_half + ((double)i + 0.5) * c->px;
			double R = KERNEL_SQRT(x * x + z * z);
			double phi = atan2(z, x);
			double ad = 0.0;
			double young = gb_arms(c, R, phi, shared, &ad);
			double g = 0.0;
			if (shared) g = ad;
			else if (c->g_mode == 2) g = gb_dust_surface(c, R, phi);
			else if (c->g_mode == 3) g = gb_dust_arm(c, R, phi);
			double b = 0.0;
			if (c->b_mode == 1) b = exp(-R / c->b_p0) * c->b_p1;
			else if (c->b_mode == 2) b = gb_inman_surface(c->disc_discs, c->n_disc_discs, c->b_p0, R) * c->b_p1;
			else if (c->b_mode == 3) b = gb_spiral_plane(c, R, phi);
			row[i * 3 + 0] = (float)young;
			row[i * 3 + 1] = (float)g;
			row[i * 3 + 2] = (float)b;
		}
	}
}

typedef struct {
	const GalBakeCtx *c;
	const double *sum;
	const double *cnt;
	const double *top;
	double share;
} GatherWriteCtx;

static void gb_gather_write_worker(void *vctx, size_t tid) {
	GatherWriteCtx *gw = (GatherWriteCtx *)vctx;
	const GalBakeCtx *c = gw->c;
	int n = c->arm_n;
	int j0 = (int)((size_t)n * tid / (size_t)c->nthreads);
	int j1 = (int)((size_t)n * (tid + 1) / (size_t)c->nthreads);
	for (int j = j0; j < j1; j++) {
		double z = -c->arm_half + ((double)j + 0.5) * c->px;
		float *row = c->pix + (size_t)j * (size_t)n * 3u;
		for (int i = 0; i < n; i++) {
			double x = -c->arm_half + ((double)i + 0.5) * c->px;
			double R = KERNEL_SQRT(x * x + z * z);
			int k = (int)(R / c->px);
			double mean = gw->sum[k] / jmax(gw->cnt[k], 1.0);
			double cr = (double)row[i * 3 + 0];
			double cb = (double)row[i * 3 + 2];
			double rel = mean > 1e-12 ? cr / mean : 0.0;
			double pres = gb_arm_presence(c, R);
			double t = gb_thin_surface(c, R);
			double fy = mean > 1e-12 ? gw->share * pres : 0.0;
			row[i * 3 + 0] = (float)(t * ((1.0 - fy) + fy * rel));
			if (c->n_contrast > 0) {
				double cc = gb_contrast(c, R) - 1.0;
				double peak = mean > 1e-12 ? gw->top[k] / mean : 0.0;
				double fo = peak > 0.0 ? cc / (cc + peak) * pres : 0.0;
				row[i * 3 + 2] = (float)(cb * ((1.0 - fo) + fo * rel));
			}
		}
	}
}

static int gb_gather_light(GalBakeCtx *c, double *out_share) {
	int n = c->arm_n;
	double nb_d = ceil(c->arm_half * KERNEL_SQRT(2.0) / c->px) + 1.0;
	if (!isfinite(nb_d) || nb_d < 1.0 || nb_d > (double)INT_MAX) return 0;
	int nb = (int)nb_d;
	if ((size_t)nb > SIZE_MAX / (5u * sizeof(double))) return 0;
	double *buf = (double *)calloc((size_t)nb * 5u, sizeof(double));
	if (!buf) return 0;
	double *sum = buf;
	double *cnt = buf + nb;
	double *top = buf + nb * 2;
	double *cr = buf + nb * 3;
	double *ci = buf + nb * 4;

	for (int j = 0; j < n; j++) {
		double z = -c->arm_half + ((double)j + 0.5) * c->px;
		const float *row = c->pix + (size_t)j * (size_t)n * 3u;
		for (int i = 0; i < n; i++) {
			double x = -c->arm_half + ((double)i + 0.5) * c->px;
			int k = (int)(KERNEL_SQRT(x * x + z * z) / c->px);
			if (k < 0 || k >= nb) continue;
			double a = (double)row[i * 3 + 0];
			sum[k] += a;
			cnt[k] += 1.0;
			top[k] = jmax(top[k], a);
		}
	}

	double share = c->thin_share;
	if (c->thin_has_a2) {
		for (int j = 0; j < n; j++) {
			double z = -c->arm_half + ((double)j + 0.5) * c->px;
			const float *row = c->pix + (size_t)j * (size_t)n * 3u;
			for (int i = 0; i < n; i++) {
				double x = -c->arm_half + ((double)i + 0.5) * c->px;
				int k = (int)(KERNEL_SQRT(x * x + z * z) / c->px);
				if (k < 0 || k >= nb) continue;
				double mean = sum[k] / jmax(cnt[k], 1.0);
				if (mean <= 1e-12) continue;
				double rel = (double)row[i * 3 + 0] / mean;
				double phi = atan2(z, x);
				cr[k] += rel * cos(2.0 * phi);
				ci[k] += rel * sin(2.0 * phi);
			}
		}
		double acc = 0.0;
		int m = 0;
		for (int k = 0; k < nb; k++) {
			double R = ((double)k + 0.5) * c->px;
			if (R < c->thin_a2r0 || R > c->thin_a2r1 || cnt[k] <= 0.0) continue;
			acc += gb_arm_presence(c, R) * KERNEL_SQRT(cr[k] * cr[k] + ci[k] * ci[k]) / cnt[k];
			m += 1;
		}
		int denom_m = m > 1 ? m : 1;
		share = kernel_clampd(c->thin_a2 / (acc / (double)denom_m), 0.0, 1.0);
	}

	GatherWriteCtx gw = { c, sum, cnt, top, share };
	worker_parallel_for(c->nthreads, gb_gather_write_worker, &gw);
	free(buf);
	*out_share = share;
	return 1;
}

static double gb_peak_a2(double f, int nb, const double *a0d, const double *a0b, const double *cr, const double *ci) {
	double peak = 0.0;
	for (int k = 0; k < nb; k++) {
		double a0 = (1.0 - f) * a0d[k] + f * a0b[k];
		if (a0 > 0.0) {
			peak = jmax(peak, f * KERNEL_SQRT(cr[k] * cr[k] + ci[k] * ci[k]) / a0);
		}
	}
	return peak;
}

static int gb_add_bar(GalBakeCtx *c, double *out_share) {
	int n = c->arm_n;
	if (!(c->bar_a > 0.0) || !isfinite(c->bar_a)) return 0;
	double nb_d = ceil(2.0 * c->bar_a / GB_BAR_ANNULUS) + 1.0;
	if (!isfinite(nb_d) || nb_d < 1.0 || nb_d > (double)INT_MAX) return 0;
	int nb = (int)nb_d;
	if ((size_t)n > SIZE_MAX / ((size_t)n * sizeof(double)) || (size_t)nb > SIZE_MAX / (4u * sizeof(double))) return 0;
	double *shape = (double *)malloc((size_t)n * (size_t)n * sizeof(double));
	double *ann = (double *)calloc((size_t)nb * 4u, sizeof(double));
	if (!shape || !ann) { free(shape); free(ann); return 0; }
	double *a0d = ann;
	double *a0b = ann + nb;
	double *cr = ann + nb * 2;
	double *ci = ann + nb * 3;

	double tot_d = 0.0, tot_b = 0.0;
	for (int j = 0; j < n; j++) {
		double z = -c->arm_half + ((double)j + 0.5) * c->px;
		const float *row = c->pix + (size_t)j * (size_t)n * 3u;
		for (int i = 0; i < n; i++) {
			double x = -c->arm_half + ((double)i + 0.5) * c->px;
			double u = x * c->bar_cos + z * c->bar_sin;
			double v = -x * c->bar_sin + z * c->bar_cos;
			double ua = u / c->bar_a;
			double vqa = v / (c->bar_q * c->bar_a);
			double m2 = ua * ua + vqa * vqa;
			double sh = m2 < 1.0 ? pow(1.0 - m2, 2.0) : 0.0;
			shape[(size_t)j * (size_t)n + (size_t)i] = sh;
			tot_b += sh;
			tot_d += (double)row[i * 3 + 2];
		}
	}
	for (int j = 0; j < n; j++) {
		double z = -c->arm_half + ((double)j + 0.5) * c->px;
		const float *row = c->pix + (size_t)j * (size_t)n * 3u;
		for (int i = 0; i < n; i++) {
			double x = -c->arm_half + ((double)i + 0.5) * c->px;
			double kd = KERNEL_SQRT(x * x + z * z) / GB_BAR_ANNULUS;
			if (!(kd >= 0.0) || kd >= (double)nb) continue;
			int k = (int)kd;
			double phi = atan2(z, x);
			double sb = shape[(size_t)j * (size_t)n + (size_t)i] / tot_b;
			a0d[k] += (double)row[i * 3 + 2] / tot_d;
			a0b[k] += sb;
			cr[k] += sb * cos(2.0 * phi);
			ci[k] += sb * sin(2.0 * phi);
		}
	}
	double lo = 0.0, hi = 1.0;
	for (int it = 0; it < 60; it++) {
		double f = 0.5 * (lo + hi);
		if (gb_peak_a2(f, nb, a0d, a0b, cr, ci) < c->bar_want) lo = f;
		else hi = f;
	}
	double f = 0.5 * (lo + hi);
	for (int j = 0; j < n; j++) {
		float *row = c->pix + (size_t)j * (size_t)n * 3u;
		for (int i = 0; i < n; i++) {
			double cb = (double)row[i * 3 + 2];
			row[i * 3 + 2] = (float)((1.0 - f) * cb + f * tot_d * shape[(size_t)j * (size_t)n + (size_t)i] / tot_b);
		}
	}
	free(shape);
	free(ann);
	*out_share = f;
	return 1;
}

void astrarium_gal_bake_arms(double *A) {
	if (!kernel_count(A[0])) return;
	long long len = (long long)(int)A[0];
	if (len < GB_HDR) return;
	if (!kernel_count(A[8]) || !kernel_count(A[14]) || !kernel_count(A[20]) ||
		!kernel_count(A[21]) || !kernel_count(A[32]) || !kernel_count(A[44]) ||
		!kernel_count(A[45]) || !kernel_count(A[46]) || !kernel_count(A[47]) ||
		!kernel_count(A[48]) || !kernel_count(A[49]) || !kernel_count(A[50]) ||
		!kernel_count(A[51])) return;

	GalBakeCtx ctx;
	ctx.arm_n = (int)A[8];
	ctx.arm_half = A[9];
	if (ctx.arm_n <= 0 || !(ctx.arm_half > 0.0) || !isfinite(ctx.arm_half)) return;
	ctx.px = 2.0 * ctx.arm_half / (double)ctx.arm_n;
	ctx.arm_mirror = A[10] != 0.0;
	ctx.arm_growth = A[11];
	ctx.arm_rmin = A[12];
	ctx.arm_rmax = A[13];
	ctx.arm_turns = (int)A[14];
	ctx.arm_fade = A[15];
	ctx.arm_rise_x = A[16];
	ctx.arm_rise_y = A[17];
	ctx.env_hr = A[18];
	ctx.env_hole = A[19];
	ctx.g_mode = (int)A[20];
	ctx.b_mode = (int)A[21];
	/* A[22..24] hold (ca, rm, ra) for g_mode 1/3, or (r_break, sig_in, sig_out) for g_mode 2. */
	ctx.dust_ca = A[22];
	ctx.dust_rm = A[23];
	ctx.dust_ra = A[24];
	ctx.dust_rbreak = A[22];
	ctx.dust_sig_in = A[23];
	ctx.dust_sig_out = A[24];
	ctx.dust_share = A[25];
	ctx.dust_outer_h = A[26];
	ctx.b_p0 = A[27];
	ctx.b_p1 = A[28];
	ctx.b_p2 = A[29];
	ctx.b_p3 = A[30];
	ctx.b_p4 = A[31];
	ctx.thin_mode = (int)A[32];
	ctx.thin_has_a2 = A[33] != 0.0;
	ctx.thin_share = A[34];
	ctx.thin_a2 = A[35];
	ctx.thin_a2r0 = A[36];
	ctx.thin_a2r1 = A[37];
	ctx.thin_p0 = A[38];
	ctx.thin_bol = A[39];
	ctx.has_bar = A[40] != 0.0;
	ctx.bar_a = A[41];
	ctx.bar_q = A[42];
	ctx.bar_want = A[43];
	ctx.n_arms = (int)A[44];
	ctx.n_decay = (int)A[45];
	ctx.n_dust_discs = (int)A[46];
	ctx.n_lanes = (int)A[47];
	ctx.n_disc_discs = (int)A[48];
	ctx.n_thin_discs = (int)A[49];
	ctx.n_contrast = (int)A[50];
	long long pix_off = (long long)(int)A[51];
	ctx.bar_cos = A[52];
	ctx.bar_sin = A[53];

	if (ctx.n_lanes > ctx.n_arms) return;
	long long off = GB_HDR;
	ctx.arm_a = &A[off]; off += (long long)ctx.n_arms * 4LL;
	ctx.arm_b = &A[off]; off += (long long)ctx.n_arms * 4LL;
	ctx.arm_decay = &A[off]; off += (long long)ctx.n_decay;
	ctx.dust_discs = &A[off]; off += (long long)ctx.n_dust_discs * 6LL;
	ctx.lanes = &A[off]; off += (long long)ctx.n_lanes * 4LL;
	ctx.disc_discs = &A[off]; off += (long long)ctx.n_disc_discs * 6LL;
	ctx.thin_discs = &A[off]; off += (long long)ctx.n_thin_discs * 6LL;
	ctx.contrast = &A[off]; off += (long long)ctx.n_contrast * 2LL;
	long long pix_doubles = ((long long)ctx.arm_n * (long long)ctx.arm_n * 3LL + 1LL) / 2LL;
	if (off != pix_off || pix_off + pix_doubles > len) return;

	ctx.pix = (float *)&A[pix_off];
	int cores = worker_cores();
	if (cores > WORKER_POOL_MAX) cores = WORKER_POOL_MAX;
	if (cores > ctx.arm_n) cores = ctx.arm_n;
	if (cores < 1) cores = 1;
	ctx.nthreads = cores;
	worker_parallel_for(ctx.nthreads, gb_worker, &ctx);

	double young_share = 0.0;
	if (ctx.thin_mode > 0 && !gb_gather_light(&ctx, &young_share)) return;
	double bar_share = 0.0;
	if (ctx.has_bar && !gb_add_bar(&ctx, &bar_share)) return;

	/* Row-major integrals and channel peaks match GDScript summation order bit for bit. */
	double arm_int = 0.0;
	double disc_int = 0.0;
	double mx_r = 0.0, mx_g = 0.0, mx_b = 0.0;
	int n = ctx.arm_n;
	for (int j = 0; j < n; j++) {
		double z = -ctx.arm_half + ((double)j + 0.5) * ctx.px;
		const float *row = ctx.pix + (size_t)j * (size_t)n * 3u;
		for (int i = 0; i < n; i++) {
			double x = -ctx.arm_half + ((double)i + 0.5) * ctx.px;
			double r = (double)row[i * 3 + 0];
			double g = (double)row[i * 3 + 1];
			double b = (double)row[i * 3 + 2];
			arm_int += gb_envelope(&ctx, KERNEL_SQRT(x * x + z * z)) * r;
			disc_int += b;
			double ar = fabs(r), ag = fabs(g), ab = fabs(b);
			if (ar > mx_r) mx_r = ar;
			if (ag > mx_g) mx_g = ag;
			if (ab > mx_b) mx_b = ab;
		}
	}
	A[1] = arm_int * ctx.px * ctx.px;
	A[2] = disc_int * ctx.px * ctx.px;
	A[3] = mx_r;
	A[4] = mx_g;
	A[5] = mx_b;
	A[6] = young_share;
	A[7] = bar_share;
	A[0] = 0.0;
}
