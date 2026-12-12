/* Hydrodynamic & aerodynamic loads on a floating rigid body: bit-identical twin of
 * Floater.loads() in sim/surface/floater.gd. Hulls up to FL_STACK_V vertices use
 * stack scratch to avoid per-step heap allocations during splashdown stepping. */
#include <math.h>
#include <stdint.h>
#include <stdlib.h>
#include "kernels.h"

#define FL_PROBES 5
#define FL_PROBE_STEP 1.5
#define FL_SNAP 0.1
#define FL_CD_PUSH 1.0
#define FL_CD_PULL 0.3
#define FL_CD_AIR 1.1
#define FL_STACK_V 512

static inline void fl_apply(double out[6], double fx, double fy, double fz, double cx, double cy, double cz) {
	out[0] += fx;
	out[1] += fy;
	out[2] += fz;
	out[3] += cy * fz - cz * fy;
	out[4] += cz * fx - cx * fz;
	out[5] += cx * fy - cy * fx;
}

static inline void fl_pt(const double *rel, const double *depth, int i, double dst[4]) {
	dst[0] = rel[i * 3];
	dst[1] = rel[i * 3 + 1];
	dst[2] = rel[i * 3 + 2];
	dst[3] = depth[i];
}

static inline void fl_cut(const double *rel, const double *depth, int a, int b, double dst[4]) {
	double s = depth[a] / (depth[a] - depth[b]);
	dst[0] = rel[a * 3] + s * (rel[b * 3] - rel[a * 3]);
	dst[1] = rel[a * 3 + 1] + s * (rel[b * 3 + 1] - rel[a * 3 + 1]);
	dst[2] = rel[a * 3 + 2] + s * (rel[b * 3 + 2] - rel[a * 3 + 2]);
	dst[3] = 0.0;
}

static void fl_panel(const double a[4], const double b[4], const double c[4],
		double pg, double rho, double g, double nu, double rad_omega,
		const double v[3], const double w[3], const double *uw, int ia, int still,
		double out[6], double *displaced, int *wet) {
	double e1x = b[0] - a[0], e1y = b[1] - a[1], e1z = b[2] - a[2];
	double e2x = c[0] - a[0], e2y = c[1] - a[1], e2z = c[2] - a[2];
	double nx = e1y * e2z - e1z * e2y;
	double ny = e1z * e2x - e1x * e2z;
	double nz = e1x * e2y - e1y * e2x;
	double area2 = KERNEL_SQRT(nx * nx + ny * ny + nz * nz);
	if (area2 <= 1e-14) return;
	double area = 0.5 * area2;
	double ux = nx / area2, uy = ny / area2, uz = nz / area2;
	*wet = 1;
	double pa = pg * a[3], pb = pg * b[3], pc = pg * c[3];
	double psum = pa + pb + pc;
	double fmag = area * psum / 3.0;
	out[0] -= ux * fmag;
	out[1] -= uy * fmag;
	out[2] -= uz * fmag;
	double k = area / 12.0;
	double mx = k * (pa * a[0] + pb * b[0] + pc * c[0] + psum * (a[0] + b[0] + c[0]));
	double my = k * (pa * a[1] + pb * b[1] + pc * c[1] + psum * (a[1] + b[1] + c[1]));
	double mz = k * (pa * a[2] + pb * b[2] + pc * c[2] + psum * (a[2] + b[2] + c[2]));
	out[3] -= my * uz - mz * uy;
	out[4] -= mz * ux - mx * uz;
	out[5] -= mx * uy - my * ux;
	*displaced -= area * (a[3] + b[3] + c[3]) / 3.0 * uy;
	if (still) return;
	double cx = (a[0] + b[0] + c[0]) / 3.0;
	double cy = (a[1] + b[1] + c[1]) / 3.0;
	double cz = (a[2] + b[2] + c[2]) / 3.0;
	double vx = v[0] + w[1] * cz - w[2] * cy - uw[ia * 3];
	double vy = v[1] + w[2] * cx - w[0] * cz - uw[ia * 3 + 1];
	double vz = v[2] + w[0] * cy - w[1] * cx - uw[ia * 3 + 2];
	double un = vx * ux + vy * uy + vz * uz;
	double cd = un > 0.0 ? FL_CD_PUSH : FL_CD_PULL;
	double fd = -0.5 * rho * cd * area * un * fabs(un);
	if (rad_omega > 0.0) {
		double kr = rad_omega * rad_omega / g;
		fd -= rho * g / rad_omega * area * un * exp(-kr * (a[3] + b[3] + c[3]) / 3.0);
	}
	double tx = vx - un * ux, ty = vy - un * uy, tz = vz - un * uz;
	double ut = KERNEL_SQRT(tx * tx + ty * ty + tz * tz);
	double re = jmax(ut * 4.0 / nu, 1e5);
	double cf = 0.075 / pow(log(re) / log(10.0) - 2.0, 2.0);
	double ff = -0.5 * rho * cf * area * ut;
	double fx = fd * ux + ff * tx;
	double fy = fd * uy + ff * ty;
	double fz = fd * uz + ff * tz;
	fl_apply(out, fx, fy, fz, cx, cy, cz);
}

static void fl_air(const double *rel, const double *depth, int ia, int ib, int ic,
		double rho_air, const double v[3], const double w[3], const double wind[3], double out[6]) {
	if (depth[ia] > 0.0 || depth[ib] > 0.0 || depth[ic] > 0.0) return;
	double e1x = rel[ib * 3] - rel[ia * 3];
	double e1y = rel[ib * 3 + 1] - rel[ia * 3 + 1];
	double e1z = rel[ib * 3 + 2] - rel[ia * 3 + 2];
	double e2x = rel[ic * 3] - rel[ia * 3];
	double e2y = rel[ic * 3 + 1] - rel[ia * 3 + 1];
	double e2z = rel[ic * 3 + 2] - rel[ia * 3 + 2];
	double nx = e1y * e2z - e1z * e2y;
	double ny = e1z * e2x - e1x * e2z;
	double nz = e1x * e2y - e1y * e2x;
	double area2 = KERNEL_SQRT(nx * nx + ny * ny + nz * nz);
	if (area2 <= 1e-14) return;
	double ux = nx / area2, uy = ny / area2, uz = nz / area2;
	double cx = (rel[ia * 3] + rel[ib * 3] + rel[ic * 3]) / 3.0;
	double cy = (rel[ia * 3 + 1] + rel[ib * 3 + 1] + rel[ic * 3 + 1]) / 3.0;
	double cz = (rel[ia * 3 + 2] + rel[ib * 3 + 2] + rel[ic * 3 + 2]) / 3.0;
	double vx = v[0] + w[1] * cz - w[2] * cy - wind[0];
	double vy = v[1] + w[2] * cx - w[0] * cz - wind[1];
	double vz = v[2] + w[0] * cy - w[1] * cx - wind[2];
	double un = vx * ux + vy * uy + vz * uz;
	if (un <= 0.0) return;
	double fd = -0.5 * rho_air * FL_CD_AIR * 0.5 * area2 * un * un;
	fl_apply(out, fd * ux, fd * uy, fd * uz, cx, cy, cz);
}

void astrarium_floater_loads(double *A) {
	if (!kernel_count(A[0])) return;
	int len = (int)A[0];
	if (len < FL_HDR) return;
	if (!kernel_count(A[47])) return;
	int n_hulls = (int)A[47];

	int still = A[9] != 0.0;
	int has_field = A[10] != 0.0;
	int has_chute = A[11] != 0.0;
	double g = A[12], rho = A[13], nu = A[14], rho_air = A[15], rad_omega = A[16];
	double t = A[17], probe_t0 = A[18], probe_x0 = A[19], probe_z0 = A[20];
	const double *p = &A[21];
	const double *v = &A[24];
	const double *w = &A[27];
	const double *rot = &A[30];
	const double *wind = &A[39];
	const double *chute_at = &A[42];
	double chute_area = A[45], chute_cd = A[46];
	const double *ph0 = &A[48];
	const double *ph1 = &A[73];
	const double *pd0 = &A[98];
	const double *pd1 = &A[148];

	double out[6] = { 0.0, 0.0, 0.0, 0.0, 0.0, 0.0 };
	double displaced = 0.0;
	int wet = 0;
	double pg = rho * g;
	double f_time = kernel_clampd((t - probe_t0) / FL_SNAP, 0.0, 1.0);
	double w0_time = 1.0 - f_time;
	double probe_max = (double)FL_PROBES - 1.001;

	double s_rel[FL_STACK_V * 3];
	double s_depth[FL_STACK_V];
	double s_uw[FL_STACK_V * 3];

	long long off = FL_HDR;
	long long len_ll = (long long)len;
	for (int hi = 0; hi < n_hulls; hi++) {
		if (off + 6LL > len_ll) return;
		double sc = A[off];
		double ox = A[off + 1], oy = A[off + 2], oz = A[off + 3];
		if (!kernel_count(A[off + 4]) || !kernel_count(A[off + 5])) return;
		int nv = (int)A[off + 4];
		int ntris = (int)A[off + 5];
		off += 6LL;
		long long span = (long long)nv * 3LL + (long long)ntris * 3LL;
		if (off + span > len_ll) return;
		const double *bv = &A[off];
		const double *tris = &A[off + (long long)nv * 3LL];
		off += span;
		if (sc <= 0.0 || nv == 0) continue;

		double *rel = s_rel, *depth = s_depth, *uw = s_uw;
		double *heap = NULL;
		if (nv > FL_STACK_V) {
			if ((size_t)nv > SIZE_MAX / (7u * sizeof(double))) return;
			heap = (double *)malloc((size_t)nv * 7u * sizeof(double));
			if (!heap) return;
			rel = heap;
			depth = heap + (size_t)nv * 3u;
			uw = heap + (size_t)nv * 4u;
		}

		for (int i = 0; i < nv; i++) {
			double bx = bv[(size_t)i * 3u] * sc + ox;
			double by = bv[(size_t)i * 3u + 1u] * sc + oy;
			double bz = bv[(size_t)i * 3u + 2u] * sc + oz;
			double rx = rot[0] * bx + rot[1] * by + rot[2] * bz;
			double ry = rot[3] * bx + rot[4] * by + rot[5] * bz;
			double rz = rot[6] * bx + rot[7] * by + rot[8] * bz;
			rel[(size_t)i * 3u] = rx;
			rel[(size_t)i * 3u + 1u] = ry;
			rel[(size_t)i * 3u + 2u] = rz;
			double wh = 0.0, wux = 0.0, wuy = 0.0, wuz = 0.0;
			if (!still && has_field) {
				double u = kernel_clampd((p[0] + rx - probe_x0) / FL_PROBE_STEP, 0.0, probe_max);
				double q = kernel_clampd((p[2] + rz - probe_z0) / FL_PROBE_STEP, 0.0, probe_max);
				int pi = (u >= 0.0 && u <= probe_max) ? (int)u : 0;
				int pj = (q >= 0.0 && q <= probe_max) ? (int)q : 0;
				if (pi > FL_PROBES - 2) pi = FL_PROBES - 2;
				if (pj > FL_PROBES - 2) pj = FL_PROBES - 2;
				double fu = u - (double)pi, fq = q - (double)pj;
				int a = pj * FL_PROBES + pi;
				int b = a + FL_PROBES;
				wh += w0_time * ((ph0[a] * (1.0 - fu) + ph0[a + 1] * fu) * (1.0 - fq) + (ph0[b] * (1.0 - fu) + ph0[b + 1] * fu) * fq);
				wh += f_time * ((ph1[a] * (1.0 - fu) + ph1[a + 1] * fu) * (1.0 - fq) + (ph1[b] * (1.0 - fu) + ph1[b + 1] * fu) * fq);
				wuy = ((ph1[a] - ph0[a]) * (1.0 - fu) + (ph1[a + 1] - ph0[a + 1]) * fu) / FL_SNAP;
				wux = (pd1[a * 2] - pd0[a * 2]) / FL_SNAP;
				wuz = (pd1[a * 2 + 1] - pd0[a * 2 + 1]) / FL_SNAP;
			}
			depth[i] = wh - (p[1] + ry);
			uw[(size_t)i * 3u] = wux;
			uw[(size_t)i * 3u + 1u] = wuy;
			uw[(size_t)i * 3u + 2u] = wuz;
		}

		for (int tr = 0; tr < ntris; tr++) {
			double ta = tris[(size_t)tr * 3u];
			double tb = tris[(size_t)tr * 3u + 1u];
			double tc = tris[(size_t)tr * 3u + 2u];
			if (!kernel_count(ta) || !kernel_count(tb) || !kernel_count(tc)) continue;
			int ia = (int)ta;
			int ib = (int)tb;
			int ic = (int)tc;
			if (ia >= nv || ib >= nv || ic >= nv) continue;

			int corners[3] = { ia, ib, ic };
			int wet_n = (depth[ia] > 0.0) + (depth[ib] > 0.0) + (depth[ic] > 0.0);
			if (wet_n == 3) {
				double pa[4], pb[4], pc[4];
				fl_pt(rel, depth, ia, pa);
				fl_pt(rel, depth, ib, pb);
				fl_pt(rel, depth, ic, pc);
				fl_panel(pa, pb, pc, pg, rho, g, nu, rad_omega, v, w, uw, ia, still, out, &displaced, &wet);
			} else if (wet_n == 1 || wet_n == 2) {
				for (int r = 0; r < 3; r++) {
					int a = corners[r], b = corners[(r + 1) % 3], c = corners[(r + 2) % 3];
					int a_wet = depth[a] > 0.0;
					if (wet_n == 1 && a_wet) {
						double pa[4], pab[4], pac[4];
						fl_pt(rel, depth, a, pa);
						fl_cut(rel, depth, a, b, pab);
						fl_cut(rel, depth, a, c, pac);
						fl_panel(pa, pab, pac, pg, rho, g, nu, rad_omega, v, w, uw, ia, still, out, &displaced, &wet);
						break;
					}
					if (wet_n == 2 && !a_wet) {
						double pab[4], pac[4], pb[4], pc[4];
						fl_cut(rel, depth, a, b, pab);
						fl_cut(rel, depth, a, c, pac);
						fl_pt(rel, depth, b, pb);
						fl_pt(rel, depth, c, pc);
						fl_panel(pab, pb, pc, pg, rho, g, nu, rad_omega, v, w, uw, ia, still, out, &displaced, &wet);
						fl_panel(pab, pc, pac, pg, rho, g, nu, rad_omega, v, w, uw, ia, still, out, &displaced, &wet);
						break;
					}
				}
			}
			if (!still) fl_air(rel, depth, ia, ib, ic, rho_air, v, w, wind, out);
		}
		if (heap) free(heap);
	}

	if (has_chute && !still) {
		double cx = rot[0] * chute_at[0] + rot[1] * chute_at[1] + rot[2] * chute_at[2];
		double cy = rot[3] * chute_at[0] + rot[4] * chute_at[1] + rot[5] * chute_at[2];
		double cz = rot[6] * chute_at[0] + rot[7] * chute_at[1] + rot[8] * chute_at[2];
		double vx = v[0] + w[1] * cz - w[2] * cy - wind[0];
		double vy = v[1] + w[2] * cx - w[0] * cz - wind[1];
		double vz = v[2] + w[0] * cy - w[1] * cx - wind[2];
		double s = KERNEL_SQRT(vx * vx + vy * vy + vz * vz);
		double k = -0.5 * rho_air * chute_cd * chute_area * s;
		fl_apply(out, k * vx, k * vy, k * vz, cx, cy, cz);
	}

	for (int i = 0; i < 6; i++) A[1 + i] = out[i];
	A[7] = displaced;
	A[8] = wet ? 1.0 : 0.0;
	A[0] = 0.0;
}
