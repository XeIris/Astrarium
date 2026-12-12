#include <string.h>
#include <stdatomic.h>
#include "kernels.h"
#include "workers.h"
#ifdef __aarch64__
#include <arm_neon.h>
#endif

/* Galaxy encounters (sim/galaxy/gal_encounter.gd is the GDScript twin; the two must
 * stay bit-identical, so every expression keeps its order there; only sqrt is called).
 * Massless stars in rigid galaxies about moving centres, drift–kick–drift at a fixed
 * step. Buffer: [0] length, [1] n, [2] k, [3] dt, [4] galaxies, EN_STRIDE per galaxy
 * (halo G M, a; disc G M, a, b; bulge G M, a; axes x, y, z), the centres at each
 * mid-step (k × galaxies × 3), positions and velocities (n × 3 each), then 2n doubles
 * the kernel fills with each star's float32 (x, y, z, galaxy) for drawing. */
#define EN_STRIDE 16
#define EN_CHUNK 256

static inline void en_accel_scalar(const double *P, double px, double py, double pz,
		double cx, double cy, double cz, double *acc) {
	double dx = px - cx, dy = py - cy, dz = pz - cz;
	double r = KERNEL_SQRT(dx * dx + dy * dy + dz * dz);
	if (r < 1e-6) return;
	double ax = 0.0, ay = 0.0, az = 0.0;
	for (int k = 0; k <= 5; k += 5) {
		double gmk = P[k];
		if (gmk != 0.0) {
			double ak = P[k + 1];
			double f = -gmk / (r * (r + ak) * (r + ak));
			ax += f * dx; ay += f * dy; az += f * dz;
		}
	}
	double gd = P[2];
	if (gd != 0.0) {
		const double *B = P + 7;
		double lx = dx * B[0] + dy * B[1] + dz * B[2];
		double ly = dx * B[3] + dy * B[4] + dz * B[5];
		double lz = dx * B[6] + dy * B[7] + dz * B[8];
		double b = P[4];
		double zb = KERNEL_SQRT(ly * ly + b * b);
		double sa = P[3] + zb;
		double q = lx * lx + lz * lz + sa * sa;
		double f = -gd / (q * KERNEL_SQRT(q));
		double fx = f * lx, fy = f * ly * sa / zb, fz = f * lz;
		ax += fx * B[0] + fy * B[3] + fz * B[6];
		ay += fx * B[1] + fy * B[4] + fz * B[7];
		az += fx * B[2] + fy * B[5] + fz * B[8];
	}
	acc[0] += ax; acc[1] += ay; acc[2] += az;
}

#ifdef __aarch64__
static inline float64x2_t en_pair_f64(double a, double b) {
	return vsetq_lane_f64(b, vdupq_n_f64(a), 1);
}

static inline void en_hernquist_neon2(double gmk, double ak, float64x2_t r,
		float64x2_t dx, float64x2_t dy, float64x2_t dz,
		float64x2_t *ax, float64x2_t *ay, float64x2_t *az) {
	if (gmk == 0.0) return;
	float64x2_t ra = vaddq_f64(r, vdupq_n_f64(ak));
	float64x2_t f = vdivq_f64(vdupq_n_f64(-gmk), vmulq_f64(vmulq_f64(r, ra), ra));
	*ax = vaddq_f64(*ax, vmulq_f64(f, dx));
	*ay = vaddq_f64(*ay, vmulq_f64(f, dy));
	*az = vaddq_f64(*az, vmulq_f64(f, dz));
}

/* Exact IEEE-754 double NEON evaluation for 2 stars against one galaxy.
 * Keeps every intermediate operation and order identical to en_accel_scalar. */
static inline void en_accel_neon2(const double *P,
		float64x2_t px, float64x2_t py, float64x2_t pz,
		double cx, double cy, double cz,
		float64x2_t *accx, float64x2_t *accy, float64x2_t *accz) {
	float64x2_t dx = vsubq_f64(px, vdupq_n_f64(cx));
	float64x2_t dy = vsubq_f64(py, vdupq_n_f64(cy));
	float64x2_t dz = vsubq_f64(pz, vdupq_n_f64(cz));
	float64x2_t r2 = vaddq_f64(vaddq_f64(vmulq_f64(dx, dx), vmulq_f64(dy, dy)), vmulq_f64(dz, dz));
	float64x2_t r = vsqrtq_f64(r2);
	/* Negate `r < 1e-6` rather than testing `r >= 1e-6` so NaN still propagates as in scalar. */
	uint64x2_t skip = vcltq_f64(r, vdupq_n_f64(1e-6));
	uint64x2_t ok = vreinterpretq_u64_u32(vmvnq_u32(vreinterpretq_u32_u64(skip)));
	if ((vgetq_lane_u64(ok, 0) | vgetq_lane_u64(ok, 1)) == 0) return;

	float64x2_t ax = vdupq_n_f64(0.0), ay = ax, az = ax;
	en_hernquist_neon2(P[0], P[1], r, dx, dy, dz, &ax, &ay, &az);
	en_hernquist_neon2(P[5], P[6], r, dx, dy, dz, &ax, &ay, &az);
	if (P[2] != 0.0) {
		const double *B = P + 7;
		float64x2_t b0 = vdupq_n_f64(B[0]), b1 = vdupq_n_f64(B[1]), b2 = vdupq_n_f64(B[2]);
		float64x2_t b3 = vdupq_n_f64(B[3]), b4 = vdupq_n_f64(B[4]), b5 = vdupq_n_f64(B[5]);
		float64x2_t b6 = vdupq_n_f64(B[6]), b7 = vdupq_n_f64(B[7]), b8 = vdupq_n_f64(B[8]);
		float64x2_t lx = vaddq_f64(vaddq_f64(vmulq_f64(dx, b0), vmulq_f64(dy, b1)), vmulq_f64(dz, b2));
		float64x2_t ly = vaddq_f64(vaddq_f64(vmulq_f64(dx, b3), vmulq_f64(dy, b4)), vmulq_f64(dz, b5));
		float64x2_t lz = vaddq_f64(vaddq_f64(vmulq_f64(dx, b6), vmulq_f64(dy, b7)), vmulq_f64(dz, b8));
		float64x2_t vb = vdupq_n_f64(P[4]);
		float64x2_t zb = vsqrtq_f64(vaddq_f64(vmulq_f64(ly, ly), vmulq_f64(vb, vb)));
		float64x2_t sa = vaddq_f64(vdupq_n_f64(P[3]), zb);
		float64x2_t q = vaddq_f64(vaddq_f64(vmulq_f64(lx, lx), vmulq_f64(lz, lz)), vmulq_f64(sa, sa));
		float64x2_t f = vdivq_f64(vdupq_n_f64(-P[2]), vmulq_f64(q, vsqrtq_f64(q)));
		float64x2_t fx = vmulq_f64(f, lx);
		float64x2_t fy = vdivq_f64(vmulq_f64(vmulq_f64(f, ly), sa), zb);
		float64x2_t fz = vmulq_f64(f, lz);
		ax = vaddq_f64(ax, vaddq_f64(vaddq_f64(vmulq_f64(fx, b0), vmulq_f64(fy, b3)), vmulq_f64(fz, b6)));
		ay = vaddq_f64(ay, vaddq_f64(vaddq_f64(vmulq_f64(fx, b1), vmulq_f64(fy, b4)), vmulq_f64(fz, b7)));
		az = vaddq_f64(az, vaddq_f64(vaddq_f64(vmulq_f64(fx, b2), vmulq_f64(fy, b5)), vmulq_f64(fz, b8)));
	}
	float64x2_t nx = vaddq_f64(*accx, ax);
	float64x2_t ny = vaddq_f64(*accy, ay);
	float64x2_t nz = vaddq_f64(*accz, az);
	*accx = vbslq_f64(ok, nx, *accx);
	*accy = vbslq_f64(ok, ny, *accy);
	*accz = vbslq_f64(ok, nz, *accz);
}
#endif

typedef struct {
	const double *G, *mids;
	double *pos, *vel;
	unsigned char *draw;
	int n, k, ng;
	double dt, h;
	atomic_int next;
} EnCtx;

static void en_worker(void *arg, size_t wid) {
	(void)wid;
	EnCtx *C = (EnCtx *)arg;
	const double *G = C->G, *mids = C->mids;
	double *pos = C->pos, *vel = C->vel;
	unsigned char *draw = C->draw;
	int n = C->n, k = C->k, ng = C->ng;
	double dt = C->dt, h = C->h;
#ifdef __aarch64__
	float64x2_t vdt = vdupq_n_f64(dt), vh = vdupq_n_f64(h);
	float64x2_t vzero = vdupq_n_f64(0.0);
#endif
	for (;;) {
		int lo = atomic_fetch_add_explicit(&C->next, EN_CHUNK, memory_order_relaxed);
		if (lo >= n) break;
		int hi = lo + EN_CHUNK;
		if (hi > n) hi = n;
		int i = lo;
#ifdef __aarch64__
		/* 4 stars in flight (2 NEON pairs) hides vsqrtq/vdivq latency on Apple Silicon. */
		for (; i + 4 <= hi; i += 4) {
			double *p = pos + i * 3, *v = vel + i * 3;
			float64x2_t x0 = en_pair_f64(p[0], p[3]), y0 = en_pair_f64(p[1], p[4]), z0 = en_pair_f64(p[2], p[5]);
			float64x2_t vx0 = en_pair_f64(v[0], v[3]), vy0 = en_pair_f64(v[1], v[4]), vz0 = en_pair_f64(v[2], v[5]);
			float64x2_t x1 = en_pair_f64(p[6], p[9]), y1 = en_pair_f64(p[7], p[10]), z1 = en_pair_f64(p[8], p[11]);
			float64x2_t vx1 = en_pair_f64(v[6], v[9]), vy1 = en_pair_f64(v[7], v[10]), vz1 = en_pair_f64(v[8], v[11]);
			for (int s = 0; s < k; s++) {
				x0 = vaddq_f64(x0, vmulq_f64(vx0, vh));
				y0 = vaddq_f64(y0, vmulq_f64(vy0, vh));
				z0 = vaddq_f64(z0, vmulq_f64(vz0, vh));
				x1 = vaddq_f64(x1, vmulq_f64(vx1, vh));
				y1 = vaddq_f64(y1, vmulq_f64(vy1, vh));
				z1 = vaddq_f64(z1, vmulq_f64(vz1, vh));
				float64x2_t ax0 = vzero, ay0 = vzero, az0 = vzero;
				float64x2_t ax1 = vzero, ay1 = vzero, az1 = vzero;
				for (int g = 0; g < ng; g++) {
					const double *P = G + EN_STRIDE * g;
					if (P[0] == 0.0 && P[2] == 0.0 && P[5] == 0.0) continue;
					const double *m = mids + (s * ng + g) * 3;
					en_accel_neon2(P, x0, y0, z0, m[0], m[1], m[2], &ax0, &ay0, &az0);
					en_accel_neon2(P, x1, y1, z1, m[0], m[1], m[2], &ax1, &ay1, &az1);
				}
				vx0 = vaddq_f64(vx0, vmulq_f64(ax0, vdt));
				vy0 = vaddq_f64(vy0, vmulq_f64(ay0, vdt));
				vz0 = vaddq_f64(vz0, vmulq_f64(az0, vdt));
				x0 = vaddq_f64(x0, vmulq_f64(vx0, vh));
				y0 = vaddq_f64(y0, vmulq_f64(vy0, vh));
				z0 = vaddq_f64(z0, vmulq_f64(vz0, vh));
				vx1 = vaddq_f64(vx1, vmulq_f64(ax1, vdt));
				vy1 = vaddq_f64(vy1, vmulq_f64(ay1, vdt));
				vz1 = vaddq_f64(vz1, vmulq_f64(az1, vdt));
				x1 = vaddq_f64(x1, vmulq_f64(vx1, vh));
				y1 = vaddq_f64(y1, vmulq_f64(vy1, vh));
				z1 = vaddq_f64(z1, vmulq_f64(vz1, vh));
			}
			double sx[4] = { vgetq_lane_f64(x0, 0), vgetq_lane_f64(x0, 1), vgetq_lane_f64(x1, 0), vgetq_lane_f64(x1, 1) };
			double sy[4] = { vgetq_lane_f64(y0, 0), vgetq_lane_f64(y0, 1), vgetq_lane_f64(y1, 0), vgetq_lane_f64(y1, 1) };
			double sz[4] = { vgetq_lane_f64(z0, 0), vgetq_lane_f64(z0, 1), vgetq_lane_f64(z1, 0), vgetq_lane_f64(z1, 1) };
			double svx[4] = { vgetq_lane_f64(vx0, 0), vgetq_lane_f64(vx0, 1), vgetq_lane_f64(vx1, 0), vgetq_lane_f64(vx1, 1) };
			double svy[4] = { vgetq_lane_f64(vy0, 0), vgetq_lane_f64(vy0, 1), vgetq_lane_f64(vy1, 0), vgetq_lane_f64(vy1, 1) };
			double svz[4] = { vgetq_lane_f64(vz0, 0), vgetq_lane_f64(vz0, 1), vgetq_lane_f64(vz1, 0), vgetq_lane_f64(vz1, 1) };
			for (int u = 0; u < 4; u++) {
				p[u * 3] = sx[u]; p[u * 3 + 1] = sy[u]; p[u * 3 + 2] = sz[u];
				v[u * 3] = svx[u]; v[u * 3 + 1] = svy[u]; v[u * 3 + 2] = svz[u];
				float xyz[3] = { (float)sx[u], (float)sy[u], (float)sz[u] };
				memcpy(draw + 4 * sizeof(float) * (size_t)(i + u), xyz, sizeof xyz);
			}
		}
#endif
		for (; i < hi; i++) {
			int c = i * 3;
			double x = pos[c], y = pos[c + 1], z = pos[c + 2];
			double vx = vel[c], vy = vel[c + 1], vz = vel[c + 2];
			for (int s = 0; s < k; s++) {
				x += vx * h; y += vy * h; z += vz * h;
				double acc[3] = {0.0, 0.0, 0.0};
				for (int g = 0; g < ng; g++) {
					const double *P = G + EN_STRIDE * g;
					if (P[0] == 0.0 && P[2] == 0.0 && P[5] == 0.0) continue;
					const double *m = mids + (s * ng + g) * 3;
					en_accel_scalar(P, x, y, z, m[0], m[1], m[2], acc);
				}
				vx += acc[0] * dt; vy += acc[1] * dt; vz += acc[2] * dt;
				x += vx * h; y += vy * h; z += vz * h;
			}
			pos[c] = x; pos[c + 1] = y; pos[c + 2] = z;
			vel[c] = vx; vel[c + 1] = vy; vel[c + 2] = vz;
			float xyz[3] = { (float)x, (float)y, (float)z };
			memcpy(draw + 4 * sizeof(float) * (size_t)i, xyz, sizeof xyz);
		}
	}
}

void astrarium_galaxy_encounter(double *A) {
	if (!kernel_count(A[1]) || !kernel_count(A[2]) || !kernel_count(A[4])) return;
	int n = (int)A[1], k = (int)A[2], ng = (int)A[4];
	long long fixed = EN_HDR + (long long)EN_STRIDE * ng + 8LL * n;
	if (fixed > A[0] || (ng > 0 && k > (A[0] - fixed) / (3LL * ng))) return;
	if (fixed + 3LL * k * ng != A[0]) return;
	double dt = A[3], h = dt * 0.5;
	const double *G = A + EN_HDR;
	const double *mids = G + EN_STRIDE * ng;
	double *pos = (double *)(mids + k * ng * 3);
	double *vel = pos + 3 * n;
	unsigned char *draw = (unsigned char *)(vel + 3 * n);
	EnCtx ctx = { .G = G, .mids = mids, .pos = pos, .vel = vel, .draw = draw, .n = n, .k = k, .ng = ng, .dt = dt, .h = h };
	atomic_init(&ctx.next, 0);
	int nt = 1;
	if (n >= 512 && (long long)n * k * (ng + 1) >= 4096) {
		nt = worker_cores();
		if (nt > WORKER_POOL_MAX) nt = WORKER_POOL_MAX;
		int max_chunks = (n + EN_CHUNK - 1) / EN_CHUNK;
		if (nt > max_chunks) nt = max_chunks;
		if (nt < 1) nt = 1;
	}
	worker_parallel_for(nt, en_worker, &ctx);
}
