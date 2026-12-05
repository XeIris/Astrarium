#include <stdlib.h>
#include <stdint.h>
#include <string.h>
#include <math.h>
#include <stdatomic.h>
#include "kernels.h"
#include "workers.h"
#ifdef __aarch64__
#include <arm_neon.h>
#endif

/* Live galaxies: every particle pulls on every other through a Barnes–Hut octree of
 * monopole cells with Plummer softening, kick–drift–kick at a fixed step.
 * sim/galaxy/gal_live.gd is the twin and builds and traverses the same tree in the
 * same order. Each particle's force is summed by one thread alone, so the result does
 * not depend on how many threads ran.
 * Buffer: [0] length [1] n [2] k steps [3] dt [4] θ [5] G [6] accelerations valid
 * (in/out) [7] potentials wanted [8] luminous count nl [9] threads (in: 0 for all
 * cores; out: used, or −1 when a step could not allocate its tree and the run stopped
 * there, with [2] the steps completed before the failed attempt. The caller
 * discards the output on failure), then LV_STRIDE per particle: x y z vx vy vz ax ay az m ε φ, then
 * 2·nl doubles holding the first nl particles' float32 (x, y, z, tag) for drawing. */
#define LV_STRIDE 12
#define LV_LEAF 8
#define LV_DEPTH 48
#define LV_GROUP 32
#define LV_SUPER_MG 64
#define LV_SUPER_PTS 768
#define LV_PBUF 64
#define LV_SQRT __builtin_sqrt

typedef struct {
	double gm, cx, cy, cz, ropen2, eps;
	int first, count, lo, hi;
} LvNode;

typedef struct {
	LvNode *nodes;
	int nn, cap;
	int *idx, *tmp;
	/* Leaf source coordinates packed in tree order for contiguous traversal reads. */
	double *sx, *sy, *sz, *sgm, *se;
	const double *P;
	double theta, G;
	int failed, owns_ws;
} LvTree;

typedef struct {
	LvNode *nodes;
	int nn, cap, failed;
} LvSubArena;

typedef struct {
	atomic_int busy;
	int *idx, *tmp, *groups;
	double *sx, *sy, *sz, *sgm, *se;
	LvNode *nodes;
	void *sgs;
	LvSubArena sub[64];
	int cap_n, cap_nodes;
} LvWorkspace;

static LvWorkspace g_lv_ws = {0};

static int lv_arena_node(LvSubArena *A) {
	if (A->nn == A->cap) {
		int cap = A->cap ? 2 * A->cap : 256;
		LvNode *grown = (LvNode *)realloc(A->nodes, sizeof(LvNode) * (size_t)cap);
		if (!grown) { A->failed = 1; return -1; }
		A->nodes = grown;
		A->cap = cap;
	}
	LvNode *n = &A->nodes[A->nn];
	n->first = 0; n->count = 0;
	return A->nn++;
}

/* Recursive build into a private arena; writes particle order into idx[lo..hi]
 * (using depth-parity ping-pong with tmp) and packs leaf sources into T->s*[lo..hi]. */
static void lv_fill_arena(LvSubArena *A, const LvTree *T, int nd, int lo, int hi,
		double x0, double y0, double z0, double half, int depth,
		int *src_idx, int *dst_idx, int src_is_main, double out_ms[4]) {
	const double *P = T->P;
	double m = 0.0, sx = 0.0, sy = 0.0, sz = 0.0, eps = 0.0;
	A->nodes[nd].lo = lo;
	A->nodes[nd].hi = hi;
	if (hi - lo <= LV_LEAF || depth >= LV_DEPTH) {
		if (!src_is_main) {
			memcpy(T->idx + lo, src_idx + lo, sizeof(int) * (size_t)(hi - lo));
		}
		double G = T->G;
		for (int q = lo; q < hi; q++) {
			const double *p = P + LV_STRIDE * T->idx[q];
			double px = p[0], py = p[1], pz = p[2], pm = p[9], pe = p[10];
			m += pm;
			sx += pm * px; sy += pm * py; sz += pm * pz;
			if (pe > eps) eps = pe;
			T->sx[q] = px; T->sy[q] = py; T->sz[q] = pz;
			T->sgm[q] = G * pm; T->se[q] = pe;
		}
	} else {
		int cnt[8] = {0}, off[8];
		for (int q = lo; q < hi; q++) {
			const double *p = P + LV_STRIDE * src_idx[q];
			cnt[(p[0] >= x0) | ((p[1] >= y0) << 1) | ((p[2] >= z0) << 2)]++;
		}
		int o = lo, kids = 0;
		for (int c = 0; c < 8; c++) { off[c] = o; o += cnt[c]; if (cnt[c]) kids++; }
		for (int q = lo; q < hi; q++) {
			int j = src_idx[q];
			const double *p = P + LV_STRIDE * j;
			dst_idx[off[(p[0] >= x0) | ((p[1] >= y0) << 1) | ((p[2] >= z0) << 2)]++] = j;
		}
		int first = A->nn;
		for (int c = 0; c < kids; c++) if (lv_arena_node(A) < 0) return;
		A->nodes[nd].first = first;
		A->nodes[nd].count = kids;
		double h = 0.5 * half;
		int k = 0, a = lo;
		for (int c = 0; c < 8; c++) {
			if (!cnt[c]) continue;
			double cm[4];
			lv_fill_arena(A, T, first + k, a, a + cnt[c], x0 + ((c & 1) ? h : -h),
				y0 + ((c & 2) ? h : -h), z0 + ((c & 4) ? h : -h), h, depth + 1,
				dst_idx, src_idx, !src_is_main, cm);
			if (A->failed) return;
			const LvNode *C = &A->nodes[first + k];
			m += cm[0];
			sx += cm[1]; sy += cm[2]; sz += cm[3];
			if (C->eps > eps) eps = C->eps;
			a += cnt[c];
			k++;
		}
	}
	LvNode *N = &A->nodes[nd];
	N->gm = T->G * m;
	N->eps = eps;
	out_ms[0] = m; out_ms[1] = sx; out_ms[2] = sy; out_ms[3] = sz;
	N->cx = sx / m; N->cy = sy / m; N->cz = sz / m;
	double dx = N->cx - x0, dy = N->cy - y0, dz = N->cz - z0;
	double ropen = 2.0 * half / T->theta + LV_SQRT(dx * dx + dy * dy + dz * dz);
	N->ropen2 = ropen * ropen;
}

typedef struct {
	const double *P;
	int n, nt;
	double bb[16][6];
	double rx0, ry0, rz0;
	int hist[16][8];
	int off[16][8];
	int *dst;
} LvL0Ctx;

static void lv_l0_bbox_fn(void *arg, size_t wid) {
	LvL0Ctx *C = (LvL0Ctx *)arg;
	int lo = (int)((long long)C->n * (long long)wid / C->nt);
	int hi = (int)((long long)C->n * (long long)(wid + 1) / C->nt);
	const double *p0 = C->P + LV_STRIDE * lo;
	double lx = p0[0], ly = p0[1], lz = p0[2], hx = lx, hy = ly, hz = lz;
	for (int i = lo + 1; i < hi; i++) {
		const double *p = C->P + LV_STRIDE * i;
		if (p[0] < lx) lx = p[0]; if (p[0] > hx) hx = p[0];
		if (p[1] < ly) ly = p[1]; if (p[1] > hy) hy = p[1];
		if (p[2] < lz) lz = p[2]; if (p[2] > hz) hz = p[2];
	}
	C->bb[wid][0] = lx; C->bb[wid][1] = ly; C->bb[wid][2] = lz;
	C->bb[wid][3] = hx; C->bb[wid][4] = hy; C->bb[wid][5] = hz;
}

static void lv_l0_hist_fn(void *arg, size_t wid) {
	LvL0Ctx *C = (LvL0Ctx *)arg;
	int lo = (int)((long long)C->n * (long long)wid / C->nt);
	int hi = (int)((long long)C->n * (long long)(wid + 1) / C->nt);
	int h[8] = {0};
	double rx0 = C->rx0, ry0 = C->ry0, rz0 = C->rz0;
	for (int i = lo; i < hi; i++) {
		const double *p = C->P + LV_STRIDE * i;
		h[(p[0] >= rx0) | ((p[1] >= ry0) << 1) | ((p[2] >= rz0) << 2)]++;
	}
	for (int c = 0; c < 8; c++) C->hist[wid][c] = h[c];
}

static void lv_l0_scatter_fn(void *arg, size_t wid) {
	LvL0Ctx *C = (LvL0Ctx *)arg;
	int lo = (int)((long long)C->n * (long long)wid / C->nt);
	int hi = (int)((long long)C->n * (long long)(wid + 1) / C->nt);
	int o[8];
	for (int c = 0; c < 8; c++) o[c] = C->off[wid][c];
	double rx0 = C->rx0, ry0 = C->ry0, rz0 = C->rz0;
	int *dst = C->dst;
	for (int i = lo; i < hi; i++) {
		const double *p = C->P + LV_STRIDE * i;
		dst[o[(p[0] >= rx0) | ((p[1] >= ry0) << 1) | ((p[2] >= rz0) << 2)]++] = i;
	}
}

typedef struct {
	const double *P;
	const int *src;
	int *dst;
	int lo[8], hi[8], active[8];
	double x1[8], y1[8], z1[8];
	int cnt1[8][8];
} LvL1PartCtx;

static void lv_l1_part_fn(void *arg, size_t wid) {
	LvL1PartCtx *C = (LvL1PartCtx *)arg;
	int k = (int)wid;
	if (!C->active[k]) return;
	int lo = C->lo[k], hi = C->hi[k];
	double x0 = C->x1[k], y0 = C->y1[k], z0 = C->z1[k];
	int cnt[8] = {0}, off[8];
	for (int q = lo; q < hi; q++) {
		const double *p = C->P + LV_STRIDE * C->src[q];
		cnt[(p[0] >= x0) | ((p[1] >= y0) << 1) | ((p[2] >= z0) << 2)]++;
	}
	int o = lo;
	for (int c = 0; c < 8; c++) { off[c] = o; o += cnt[c]; C->cnt1[k][c] = cnt[c]; }
	for (int q = lo; q < hi; q++) {
		int j = C->src[q];
		const double *p = C->P + LV_STRIDE * j;
		C->dst[off[(p[0] >= x0) | ((p[1] >= y0) << 1) | ((p[2] >= z0) << 2)]++] = j;
	}
}

typedef struct {
	int parent_slot;
	int lo, hi, depth, src_is_main;
	double x0, y0, z0, half;
	double ms[4];
	LvSubArena arena;
} LvBuildTask;

typedef struct {
	const LvTree *T;
	LvBuildTask *tasks;
	LvSubArena *pool_arenas;
	int ntasks;
	atomic_int next;
} LvBuildCtx;

static void lv_build_task_fn(void *ctx, size_t idx) {
	(void)idx;
	LvBuildCtx *B = (LvBuildCtx *)ctx;
	for (;;) {
		int ti = atomic_fetch_add_explicit(&B->next, 1, memory_order_relaxed);
		if (ti >= B->ntasks) break;
		LvBuildTask *t = &B->tasks[ti];
		int count = t->hi - t->lo;
		int need_cap = count / 2 + 32;
		LvSubArena *A = B->pool_arenas ? &B->pool_arenas[ti] : &t->arena;
		if (A->cap < need_cap) {
			LvNode *grown = (LvNode *)realloc(A->nodes, sizeof(LvNode) * (size_t)need_cap);
			if (!grown) { A->failed = 1; t->arena.failed = 1; continue; }
			A->nodes = grown;
			A->cap = need_cap;
		}
		A->nn = 0;
		A->failed = 0;
		int root = lv_arena_node(A);
		if (root < 0) { t->arena.failed = 1; continue; }
		int *src = t->src_is_main ? B->T->idx : B->T->tmp;
		int *dst = t->src_is_main ? B->T->tmp : B->T->idx;
		lv_fill_arena(A, B->T, root, t->lo, t->hi, t->x0, t->y0, t->z0,
			t->half, t->depth, src, dst, t->src_is_main, t->ms);
		t->arena = *A;
	}
}

static void lv_finish_node(LvNode *N, double m, double sx, double sy, double sz, double eps,
		double x0, double y0, double z0, double half, double theta, double G) {
	N->gm = G * m;
	N->eps = eps;
	N->cx = sx / m; N->cy = sy / m; N->cz = sz / m;
	double dx = N->cx - x0, dy = N->cy - y0, dz = N->cz - z0;
	double ropen = 2.0 * half / theta + LV_SQRT(dx * dx + dy * dy + dz * dz);
	N->ropen2 = ropen * ropen;
}

typedef struct {
	int g_start, g_count;
} LvSuperGroup;

static int lv_alloc_ws(LvTree *T, int n) {
	size_t alloc_n = (size_t)n + 8;
	int expected = 0;
	if (atomic_compare_exchange_strong(&g_lv_ws.busy, &expected, 1)) {
		T->owns_ws = 1;
		if (g_lv_ws.cap_n < n) {
			int *idx = (int *)realloc(g_lv_ws.idx, sizeof(int) * alloc_n);
			int *tmp = (int *)realloc(g_lv_ws.tmp, sizeof(int) * alloc_n);
			double *sx = (double *)realloc(g_lv_ws.sx, sizeof(double) * alloc_n);
			double *sy = (double *)realloc(g_lv_ws.sy, sizeof(double) * alloc_n);
			double *sz = (double *)realloc(g_lv_ws.sz, sizeof(double) * alloc_n);
			double *sgm = (double *)realloc(g_lv_ws.sgm, sizeof(double) * alloc_n);
			double *se = (double *)realloc(g_lv_ws.se, sizeof(double) * alloc_n);
			if (idx) g_lv_ws.idx = idx;
			if (tmp) g_lv_ws.tmp = tmp;
			if (sx) g_lv_ws.sx = sx;
			if (sy) g_lv_ws.sy = sy;
			if (sz) g_lv_ws.sz = sz;
			if (sgm) g_lv_ws.sgm = sgm;
			if (se) g_lv_ws.se = se;
			if (!idx || !tmp || !sx || !sy || !sz || !sgm || !se) return 0;
			g_lv_ws.cap_n = n;
		}
		T->idx = g_lv_ws.idx; T->tmp = g_lv_ws.tmp;
		T->sx = g_lv_ws.sx; T->sy = g_lv_ws.sy; T->sz = g_lv_ws.sz;
		T->sgm = g_lv_ws.sgm; T->se = g_lv_ws.se;
		return 1;
	}
	T->owns_ws = 0;
	T->idx = (int *)malloc(sizeof(int) * alloc_n);
	T->tmp = (int *)malloc(sizeof(int) * alloc_n);
	T->sx = (double *)malloc(sizeof(double) * alloc_n);
	T->sy = (double *)malloc(sizeof(double) * alloc_n);
	T->sz = (double *)malloc(sizeof(double) * alloc_n);
	T->sgm = (double *)malloc(sizeof(double) * alloc_n);
	T->se = (double *)malloc(sizeof(double) * alloc_n);
	return T->idx && T->tmp && T->sx && T->sy && T->sz && T->sgm && T->se;
}

static int lv_alloc_nodes(LvTree *T, int total_nn) {
	if (T->owns_ws) {
		if (g_lv_ws.cap_nodes < total_nn) {
			int cap = total_nn + total_nn / 4 + 64;
			LvNode *nodes = (LvNode *)realloc(g_lv_ws.nodes, sizeof(LvNode) * (size_t)cap);
			int *groups = (int *)realloc(g_lv_ws.groups, sizeof(int) * (size_t)cap);
			void *sgs = realloc(g_lv_ws.sgs, sizeof(LvSuperGroup) * (size_t)cap);
			if (nodes) g_lv_ws.nodes = nodes;
			if (groups) g_lv_ws.groups = groups;
			if (sgs) g_lv_ws.sgs = sgs;
			if (!nodes || !groups || !sgs) return 0;
			g_lv_ws.cap_nodes = cap;
		}
		T->nodes = g_lv_ws.nodes;
		T->cap = g_lv_ws.cap_nodes;
		return 1;
	}
	T->nodes = (LvNode *)malloc(sizeof(LvNode) * (size_t)total_nn);
	T->cap = T->nodes ? total_nn : 0;
	return T->nodes != NULL;
}

static void lv_free(LvTree *T) {
	if (T->owns_ws) {
		atomic_store(&g_lv_ws.busy, 0);
	} else {
		free(T->nodes); free(T->idx); free(T->tmp);
		free(T->sx); free(T->sy); free(T->sz); free(T->sgm); free(T->se);
	}
	T->nodes = NULL; T->idx = T->tmp = NULL;
	T->sx = T->sy = T->sz = T->sgm = T->se = NULL;
	T->cap = T->nn = 0;
	T->owns_ws = 0;
}

static void lv_build(LvTree *T, const double *P, int n, double theta, double G, int threads) {
	T->P = P;
	T->theta = theta;
	T->G = G;
	T->nn = 0;
	T->failed = 0;
	if (!lv_alloc_ws(T, n)) { T->failed = 1; return; }
	/* Finite padding tail lets the padded NEON accumulator avoid scalar tails safely. */
	for (int p = 0; p < 8; p++) {
		T->sx[n + p] = 0.0; T->sy[n + p] = 0.0; T->sz[n + p] = 0.0;
		T->sgm[n + p] = 0.0; T->se[n + p] = 1.0;
	}

	int nt = threads > 0 ? threads : worker_cores();
	if (nt > 64) nt = 64;
	if (n < 2048 || nt <= 1) {
		double lx = P[0], ly = P[1], lz = P[2], hx = lx, hy = ly, hz = lz;
		for (int i = 0; i < n; i++) {
			T->idx[i] = i;
			const double *p = P + LV_STRIDE * i;
			if (p[0] < lx) lx = p[0]; if (p[0] > hx) hx = p[0];
			if (p[1] < ly) ly = p[1]; if (p[1] > hy) hy = p[1];
			if (p[2] < lz) lz = p[2]; if (p[2] > hz) hz = p[2];
		}
		double half = 0.0;
		if (0.5 * (hx - lx) > half) half = 0.5 * (hx - lx);
		if (0.5 * (hy - ly) > half) half = 0.5 * (hy - ly);
		if (0.5 * (hz - lz) > half) half = 0.5 * (hz - lz);
		if (half <= 0.0) half = 1.0;
		double rx0 = 0.5 * (lx + hx), ry0 = 0.5 * (ly + hy), rz0 = 0.5 * (lz + hz);

		LvSubArena arena = {0};
		arena.cap = n / 2 + 64;
		arena.nodes = (LvNode *)malloc(sizeof(LvNode) * (size_t)arena.cap);
		if (!arena.nodes) { T->failed = 1; return; }
		int root = lv_arena_node(&arena);
		double ms[4];
		if (root >= 0) lv_fill_arena(&arena, T, root, 0, n, rx0, ry0, rz0, half, 0, T->idx, T->tmp, 1, ms);
		if (arena.failed || !lv_alloc_nodes(T, arena.nn)) {
			free(arena.nodes);
			T->failed = 1;
			return;
		}
		memcpy(T->nodes, arena.nodes, sizeof(LvNode) * (size_t)arena.nn);
		T->nn = arena.nn;
		free(arena.nodes);
		return;
	}

	LvL0Ctx l0;
	l0.P = P; l0.n = n; l0.nt = nt < 16 ? nt : 16; l0.dst = T->tmp;
	worker_parallel_for(l0.nt, lv_l0_bbox_fn, &l0);
	double lx = l0.bb[0][0], ly = l0.bb[0][1], lz = l0.bb[0][2];
	double hx = l0.bb[0][3], hy = l0.bb[0][4], hz = l0.bb[0][5];
	for (int w = 1; w < l0.nt; w++) {
		if (l0.bb[w][0] < lx) lx = l0.bb[w][0];
		if (l0.bb[w][1] < ly) ly = l0.bb[w][1];
		if (l0.bb[w][2] < lz) lz = l0.bb[w][2];
		if (l0.bb[w][3] > hx) hx = l0.bb[w][3];
		if (l0.bb[w][4] > hy) hy = l0.bb[w][4];
		if (l0.bb[w][5] > hz) hz = l0.bb[w][5];
	}
	double half = 0.0;
	if (0.5 * (hx - lx) > half) half = 0.5 * (hx - lx);
	if (0.5 * (hy - ly) > half) half = 0.5 * (hy - ly);
	if (0.5 * (hz - lz) > half) half = 0.5 * (hz - lz);
	if (half <= 0.0) half = 1.0;
	double rx0 = 0.5 * (lx + hx), ry0 = 0.5 * (ly + hy), rz0 = 0.5 * (lz + hz);
	l0.rx0 = rx0; l0.ry0 = ry0; l0.rz0 = rz0;

	worker_parallel_for(l0.nt, lv_l0_hist_fn, &l0);
	int cnt0[8] = {0}, base = 0;
	for (int c = 0; c < 8; c++) {
		for (int w = 0; w < l0.nt; w++) {
			l0.off[w][c] = base;
			base += l0.hist[w][c];
			cnt0[c] += l0.hist[w][c];
		}
	}
	worker_parallel_for(l0.nt, lv_l0_scatter_fn, &l0);

	LvNode top[73];
	int top_nn = 1;
	memset(&top[0], 0, sizeof(LvNode));
	top[0].lo = 0; top[0].hi = n;
	int kids0 = 0;
	for (int c = 0; c < 8; c++) if (cnt0[c]) kids0++;
	top[0].first = 1;
	top[0].count = kids0;
	top_nn += kids0;

	double h1 = 0.5 * half;
	int split_thresh = n / 16;
	if (split_thresh < LV_LEAF * 4) split_thresh = LV_LEAF * 4;

	LvL1PartCtx l1p;
	memset(&l1p, 0, sizeof l1p);
	l1p.P = P; l1p.src = T->tmp; l1p.dst = T->idx;
	int a0 = 0, k0 = 0, any_l1 = 0;
	for (int c0 = 0; c0 < 8; c0++) {
		if (!cnt0[c0]) continue;
		l1p.lo[k0] = a0; l1p.hi[k0] = a0 + cnt0[c0];
		l1p.x1[k0] = rx0 + ((c0 & 1) ? h1 : -h1);
		l1p.y1[k0] = ry0 + ((c0 & 2) ? h1 : -h1);
		l1p.z1[k0] = rz0 + ((c0 & 4) ? h1 : -h1);
		if (cnt0[c0] > split_thresh && cnt0[c0] > LV_LEAF) { l1p.active[k0] = 1; any_l1 = 1; }
		a0 += cnt0[c0];
		k0++;
	}
	if (any_l1) worker_parallel_for(kids0, lv_l1_part_fn, &l1p);

	typedef struct { int nd, first_task, ntasks; double x0, y0, z0, half; } L1Split;
	L1Split l1_splits[8];
	int n_l1 = 0, l1_is_split[8] = {0}, l1_task_idx[8] = {0};
	LvBuildTask tasks[64];
	int ntasks = 0;
	for (int k = 0; k < kids0; k++) {
		int nd1 = 1 + k;
		memset(&top[nd1], 0, sizeof(LvNode));
		top[nd1].lo = l1p.lo[k]; top[nd1].hi = l1p.hi[k];
		if (l1p.active[k]) {
			int kids1 = 0;
			for (int c1 = 0; c1 < 8; c1++) if (l1p.cnt1[k][c1]) kids1++;
			int first2 = top_nn;
			top[nd1].first = first2;
			top[nd1].count = kids1;
			top_nn += kids1;
			l1_is_split[k] = 1;
			l1_splits[n_l1] = (L1Split){ nd1, ntasks, kids1, l1p.x1[k], l1p.y1[k], l1p.z1[k], h1 };
			l1_task_idx[k] = n_l1++;
			double h2 = 0.5 * h1;
			int a1 = l1p.lo[k], k1 = 0;
			for (int c1 = 0; c1 < 8; c1++) {
				int cc = l1p.cnt1[k][c1];
				if (!cc) continue;
				LvBuildTask *tk = &tasks[ntasks++];
				memset(tk, 0, sizeof(*tk));
				tk->parent_slot = first2 + k1;
				tk->lo = a1; tk->hi = a1 + cc;
				tk->depth = 2; tk->src_is_main = 1;
				tk->x0 = l1p.x1[k] + ((c1 & 1) ? h2 : -h2);
				tk->y0 = l1p.y1[k] + ((c1 & 2) ? h2 : -h2);
				tk->z0 = l1p.z1[k] + ((c1 & 4) ? h2 : -h2);
				tk->half = h2;
				a1 += cc;
				k1++;
			}
		} else {
			l1_is_split[k] = 0;
			l1_task_idx[k] = ntasks;
			LvBuildTask *tk = &tasks[ntasks++];
			memset(tk, 0, sizeof(*tk));
			tk->parent_slot = nd1;
			tk->lo = l1p.lo[k]; tk->hi = l1p.hi[k];
			tk->depth = 1; tk->src_is_main = 0;
			tk->x0 = l1p.x1[k]; tk->y0 = l1p.y1[k]; tk->z0 = l1p.z1[k];
			tk->half = h1;
		}
	}

	LvBuildCtx bctx;
	bctx.T = T; bctx.tasks = tasks;
	bctx.pool_arenas = T->owns_ws ? g_lv_ws.sub : NULL;
	bctx.ntasks = ntasks;
	atomic_init(&bctx.next, 0);
	int bworkers = nt < ntasks ? nt : ntasks;
	worker_parallel_for(bworkers, lv_build_task_fn, &bctx);

	int total_nn = top_nn;
	for (int i = 0; i < ntasks; i++) {
		if (tasks[i].arena.failed) { T->failed = 1; break; }
		total_nn += tasks[i].arena.nn - 1;
	}
	if (!T->failed && !lv_alloc_nodes(T, total_nn)) T->failed = 1;
	if (T->failed) {
		if (!T->owns_ws) {
			for (int i = 0; i < ntasks; i++) free(tasks[i].arena.nodes);
		}
		return;
	}
	T->nn = total_nn;
	memcpy(T->nodes, top, sizeof(LvNode) * (size_t)top_nn);
	int cursor = top_nn;
	for (int i = 0; i < ntasks; i++) {
		LvBuildTask *tk = &tasks[i];
		LvNode *src = tk->arena.nodes;
		int sn = tk->arena.nn;
		int slot = tk->parent_slot;
		T->nodes[slot] = src[0];
		if (sn > 1) {
			int delta = cursor - 1;
			T->nodes[slot].first = src[0].first + delta;
			LvNode *dst = T->nodes + cursor;
			memcpy(dst, src + 1, sizeof(LvNode) * (size_t)(sn - 1));
			for (int j = 0; j < sn - 1; j++) {
				if (dst[j].count > 0) dst[j].first += delta;
			}
			cursor += sn - 1;
		}
		if (!T->owns_ws) free(src);
	}

	/* Combine level-1 split parents, then root, in exact octant order. */
	double l1_ms[8][4];
	for (int s = 0; s < n_l1; s++) {
		const L1Split *sp = &l1_splits[s];
		double m = 0.0, sx = 0.0, sy = 0.0, sz = 0.0, eps = 0.0;
		for (int j = 0; j < sp->ntasks; j++) {
			const LvBuildTask *tk = &tasks[sp->first_task + j];
			m += tk->ms[0]; sx += tk->ms[1]; sy += tk->ms[2]; sz += tk->ms[3];
			double ce = T->nodes[tk->parent_slot].eps;
			if (ce > eps) eps = ce;
		}
		l1_ms[s][0] = m; l1_ms[s][1] = sx; l1_ms[s][2] = sy; l1_ms[s][3] = sz;
		lv_finish_node(&T->nodes[sp->nd], m, sx, sy, sz, eps, sp->x0, sp->y0, sp->z0, sp->half, theta, G);
	}
	double rm = 0.0, rsx = 0.0, rsy = 0.0, rsz = 0.0, reps = 0.0;
	for (int k = 0; k < kids0; k++) {
		const double *ms = l1_is_split[k] ? l1_ms[l1_task_idx[k]] : tasks[l1_task_idx[k]].ms;
		rm += ms[0]; rsx += ms[1]; rsy += ms[2]; rsz += ms[3];
		double ce = T->nodes[1 + k].eps;
		if (ce > reps) reps = ce;
	}
	lv_finish_node(&T->nodes[0], rm, rsx, rsy, rsz, reps, rx0, ry0, rz0, half, theta, G);
}

static inline double lv_gap(double c, double lo, double hi) {
	double left = lo - c, right = c - hi;
	double gap = left > right ? left : right;
	return gap > 0.0 ? gap : 0.0;
}

typedef struct { double *x, *y, *z, *gm, *e; int *j; int len, cap, failed; } LvList;

static int lv_grow(void **p, size_t bytes) {
	void *q = realloc(*p, bytes);
	if (!q) return 0;
	*p = q;
	return 1;
}

static void lv_push(LvList *L, double x, double y, double z, double gm, double e, int j) {
	if (L->failed) return;
	if (L->len == L->cap) {
		int cap = L->cap ? 2 * L->cap : 4096;
		size_t d = sizeof(double) * (size_t)cap;
		int ok = lv_grow((void **)&L->x, d) & lv_grow((void **)&L->y, d) & lv_grow((void **)&L->z, d)
			& lv_grow((void **)&L->gm, d) & lv_grow((void **)&L->e, d) & lv_grow((void **)&L->j, sizeof(int) * (size_t)cap);
		if (!ok) { L->failed = 1; return; }
		L->cap = cap;
	}
	L->x[L->len] = x; L->y[L->len] = y; L->z[L->len] = z;
	L->gm[L->len] = gm; L->e[L->len] = e; L->j[L->len] = j;
	L->len++;
}

#ifdef __aarch64__
#define LV_NEON_STEP(X, Y, Z, E, AX, AY, AZ, VCX, VCY, VCZ, VGM, VEQ) do { \
	float64x2_t _s = vmaxq_f64(E, VEQ); \
	float64x2_t _dx = vsubq_f64(VCX, X); \
	float64x2_t _dy = vsubq_f64(VCY, Y); \
	float64x2_t _dz = vsubq_f64(VCZ, Z); \
	float64x2_t _r2 = vaddq_f64(vaddq_f64(vaddq_f64(vmulq_f64(_dx, _dx), vmulq_f64(_dy, _dy)), vmulq_f64(_dz, _dz)), vmulq_f64(_s, _s)); \
	float64x2_t _f = vdivq_f64(VGM, vmulq_f64(_r2, vsqrtq_f64(_r2))); \
	AX = vaddq_f64(AX, vmulq_f64(_f, _dx)); \
	AY = vaddq_f64(AY, vmulq_f64(_f, _dy)); \
	AZ = vaddq_f64(AZ, vmulq_f64(_f, _dz)); \
} while (0)
#endif

/* Register-pinned SoA force accumulation on targets [lo..hi) across sources [0..ns).
 * Keeps summation order (q = 0..ns-1) and IEEE-754 operations exact. On ARM64, odd
 * slices save/restore 1 pad lane so every target executes in 2/4/6/8-wide NEON. */
static inline void lv_accum_slice(const double *tx, const double *ty, const double *tz, const double *te,
		double *tax, double *tay, double *taz, int lo, int hi,
		const double *scx, const double *scy, const double *scz, const double *sgm, const double *seq, int ns) {
	if (ns <= 0 || lo >= hi) return;
#ifdef __aarch64__
	int rem = (hi - lo) & 1;
	double sv_ax = 0.0, sv_ay = 0.0, sv_az = 0.0;
	int hi2 = hi;
	if (rem) {
		sv_ax = tax[hi]; sv_ay = tay[hi]; sv_az = taz[hi];
		hi2 = hi + 1;
	}
	int a = lo;
	/* 8-wide reloads te from L1 to keep 24 pinned target regs and avoid register spills. */
	for (; a + 8 <= hi2; a += 8) {
		float64x2_t x0 = vld1q_f64(tx + a),   x1 = vld1q_f64(tx + a + 2),   x2 = vld1q_f64(tx + a + 4),   x3 = vld1q_f64(tx + a + 6);
		float64x2_t y0 = vld1q_f64(ty + a),   y1 = vld1q_f64(ty + a + 2),   y2 = vld1q_f64(ty + a + 4),   y3 = vld1q_f64(ty + a + 6);
		float64x2_t z0 = vld1q_f64(tz + a),   z1 = vld1q_f64(tz + a + 2),   z2 = vld1q_f64(tz + a + 4),   z3 = vld1q_f64(tz + a + 6);
		float64x2_t ax0 = vld1q_f64(tax + a), ax1 = vld1q_f64(tax + a + 2), ax2 = vld1q_f64(tax + a + 4), ax3 = vld1q_f64(tax + a + 6);
		float64x2_t ay0 = vld1q_f64(tay + a), ay1 = vld1q_f64(tay + a + 2), ay2 = vld1q_f64(tay + a + 4), ay3 = vld1q_f64(tay + a + 6);
		float64x2_t az0 = vld1q_f64(taz + a), az1 = vld1q_f64(taz + a + 2), az2 = vld1q_f64(taz + a + 4), az3 = vld1q_f64(taz + a + 6);
		for (int q = 0; q < ns; q++) {
			float64x2_t vcx = vdupq_n_f64(scx[q]), vcy = vdupq_n_f64(scy[q]), vcz = vdupq_n_f64(scz[q]);
			float64x2_t vgm = vdupq_n_f64(sgm[q]), veq = vdupq_n_f64(seq[q]);
			LV_NEON_STEP(x0, y0, z0, vld1q_f64(te + a),     ax0, ay0, az0, vcx, vcy, vcz, vgm, veq);
			LV_NEON_STEP(x1, y1, z1, vld1q_f64(te + a + 2), ax1, ay1, az1, vcx, vcy, vcz, vgm, veq);
			LV_NEON_STEP(x2, y2, z2, vld1q_f64(te + a + 4), ax2, ay2, az2, vcx, vcy, vcz, vgm, veq);
			LV_NEON_STEP(x3, y3, z3, vld1q_f64(te + a + 6), ax3, ay3, az3, vcx, vcy, vcz, vgm, veq);
		}
		vst1q_f64(tax + a, ax0); vst1q_f64(tax + a + 2, ax1); vst1q_f64(tax + a + 4, ax2); vst1q_f64(tax + a + 6, ax3);
		vst1q_f64(tay + a, ay0); vst1q_f64(tay + a + 2, ay1); vst1q_f64(tay + a + 4, ay2); vst1q_f64(tay + a + 6, ay3);
		vst1q_f64(taz + a, az0); vst1q_f64(taz + a + 2, az1); vst1q_f64(taz + a + 4, az2); vst1q_f64(taz + a + 6, az3);
	}
	if (a + 6 <= hi2) {
		float64x2_t x0 = vld1q_f64(tx + a),   x1 = vld1q_f64(tx + a + 2),   x2 = vld1q_f64(tx + a + 4);
		float64x2_t y0 = vld1q_f64(ty + a),   y1 = vld1q_f64(ty + a + 2),   y2 = vld1q_f64(ty + a + 4);
		float64x2_t z0 = vld1q_f64(tz + a),   z1 = vld1q_f64(tz + a + 2),   z2 = vld1q_f64(tz + a + 4);
		float64x2_t e0 = vld1q_f64(te + a),   e1 = vld1q_f64(te + a + 2),   e2 = vld1q_f64(te + a + 4);
		float64x2_t ax0 = vld1q_f64(tax + a), ax1 = vld1q_f64(tax + a + 2), ax2 = vld1q_f64(tax + a + 4);
		float64x2_t ay0 = vld1q_f64(tay + a), ay1 = vld1q_f64(tay + a + 2), ay2 = vld1q_f64(tay + a + 4);
		float64x2_t az0 = vld1q_f64(taz + a), az1 = vld1q_f64(taz + a + 2), az2 = vld1q_f64(taz + a + 4);
		for (int q = 0; q < ns; q++) {
			float64x2_t vcx = vdupq_n_f64(scx[q]), vcy = vdupq_n_f64(scy[q]), vcz = vdupq_n_f64(scz[q]);
			float64x2_t vgm = vdupq_n_f64(sgm[q]), veq = vdupq_n_f64(seq[q]);
			LV_NEON_STEP(x0, y0, z0, e0, ax0, ay0, az0, vcx, vcy, vcz, vgm, veq);
			LV_NEON_STEP(x1, y1, z1, e1, ax1, ay1, az1, vcx, vcy, vcz, vgm, veq);
			LV_NEON_STEP(x2, y2, z2, e2, ax2, ay2, az2, vcx, vcy, vcz, vgm, veq);
		}
		vst1q_f64(tax + a, ax0); vst1q_f64(tax + a + 2, ax1); vst1q_f64(tax + a + 4, ax2);
		vst1q_f64(tay + a, ay0); vst1q_f64(tay + a + 2, ay1); vst1q_f64(tay + a + 4, ay2);
		vst1q_f64(taz + a, az0); vst1q_f64(taz + a + 2, az1); vst1q_f64(taz + a + 4, az2);
		a += 6;
	}
	if (a + 4 <= hi2) {
		float64x2_t x0 = vld1q_f64(tx + a),   x1 = vld1q_f64(tx + a + 2);
		float64x2_t y0 = vld1q_f64(ty + a),   y1 = vld1q_f64(ty + a + 2);
		float64x2_t z0 = vld1q_f64(tz + a),   z1 = vld1q_f64(tz + a + 2);
		float64x2_t e0 = vld1q_f64(te + a),   e1 = vld1q_f64(te + a + 2);
		float64x2_t ax0 = vld1q_f64(tax + a), ax1 = vld1q_f64(tax + a + 2);
		float64x2_t ay0 = vld1q_f64(tay + a), ay1 = vld1q_f64(tay + a + 2);
		float64x2_t az0 = vld1q_f64(taz + a), az1 = vld1q_f64(taz + a + 2);
		for (int q = 0; q < ns; q++) {
			float64x2_t vcx = vdupq_n_f64(scx[q]), vcy = vdupq_n_f64(scy[q]), vcz = vdupq_n_f64(scz[q]);
			float64x2_t vgm = vdupq_n_f64(sgm[q]), veq = vdupq_n_f64(seq[q]);
			float64x2_t s0 = vmaxq_f64(e0, veq), s1 = vmaxq_f64(e1, veq);
			float64x2_t dx0 = vsubq_f64(vcx, x0), dx1 = vsubq_f64(vcx, x1);
			float64x2_t dy0 = vsubq_f64(vcy, y0), dy1 = vsubq_f64(vcy, y1);
			float64x2_t dz0 = vsubq_f64(vcz, z0), dz1 = vsubq_f64(vcz, z1);
			float64x2_t r20 = vaddq_f64(vaddq_f64(vaddq_f64(vmulq_f64(dx0, dx0), vmulq_f64(dy0, dy0)), vmulq_f64(dz0, dz0)), vmulq_f64(s0, s0));
			float64x2_t r21 = vaddq_f64(vaddq_f64(vaddq_f64(vmulq_f64(dx1, dx1), vmulq_f64(dy1, dy1)), vmulq_f64(dz1, dz1)), vmulq_f64(s1, s1));
			float64x2_t sq0 = vsqrtq_f64(r20), sq1 = vsqrtq_f64(r21);
			float64x2_t f0 = vdivq_f64(vgm, vmulq_f64(r20, sq0));
			float64x2_t f1 = vdivq_f64(vgm, vmulq_f64(r21, sq1));
			ax0 = vaddq_f64(ax0, vmulq_f64(f0, dx0)); ax1 = vaddq_f64(ax1, vmulq_f64(f1, dx1));
			ay0 = vaddq_f64(ay0, vmulq_f64(f0, dy0)); ay1 = vaddq_f64(ay1, vmulq_f64(f1, dy1));
			az0 = vaddq_f64(az0, vmulq_f64(f0, dz0)); az1 = vaddq_f64(az1, vmulq_f64(f1, dz1));
		}
		vst1q_f64(tax + a, ax0); vst1q_f64(tax + a + 2, ax1);
		vst1q_f64(tay + a, ay0); vst1q_f64(tay + a + 2, ay1);
		vst1q_f64(taz + a, az0); vst1q_f64(taz + a + 2, az1);
		a += 4;
	}
	if (a + 2 <= hi2) {
		float64x2_t x0 = vld1q_f64(tx + a), y0 = vld1q_f64(ty + a), z0 = vld1q_f64(tz + a), e0 = vld1q_f64(te + a);
		float64x2_t ax0 = vld1q_f64(tax + a), ay0 = vld1q_f64(tay + a), az0 = vld1q_f64(taz + a);
		for (int q = 0; q < ns; q++) {
			float64x2_t vcx = vdupq_n_f64(scx[q]), vcy = vdupq_n_f64(scy[q]), vcz = vdupq_n_f64(scz[q]);
			float64x2_t vgm = vdupq_n_f64(sgm[q]), veq = vdupq_n_f64(seq[q]);
			LV_NEON_STEP(x0, y0, z0, e0, ax0, ay0, az0, vcx, vcy, vcz, vgm, veq);
		}
		vst1q_f64(tax + a, ax0); vst1q_f64(tay + a, ay0); vst1q_f64(taz + a, az0);
	}
	if (rem) {
		tax[hi] = sv_ax; tay[hi] = sv_ay; taz[hi] = sv_az;
	}
#else
	for (int a = lo; a < hi; a++) {
		double x = tx[a], y = ty[a], z = tz[a], e = te[a];
		double ax = tax[a], ay = tay[a], az = taz[a];
		for (int q = 0; q < ns; q++) {
			double eq = seq[q];
			double s = e > eq ? e : eq;
			double dx = scx[q] - x, dy = scy[q] - y, dz = scz[q] - z;
			double r2 = dx * dx + dy * dy + dz * dz + s * s;
			double f = sgm[q] / (r2 * LV_SQRT(r2));
			ax += f * dx; ay += f * dy; az += f * dz;
		}
		tax[a] = ax; tay[a] = ay; taz[a] = az;
	}
#endif
}

/* Single-group walk + evaluation, used for potential queries and depth-capped oversized leaves. */
static void lv_walk_list(const LvTree *T, int g, LvList *list) {
	const LvNode *Gn = &T->nodes[g];
	int lo = Gn->lo, hi = Gn->hi;
	double lx = T->sx[lo], ly = T->sy[lo], lz = T->sz[lo];
	double hx = lx, hy = ly, hz = lz;
	for (int q = lo + 1; q < hi; q++) {
		double px = T->sx[q], py = T->sy[q], pz = T->sz[q];
		if (px < lx) lx = px; if (px > hx) hx = px;
		if (py < ly) ly = py; if (py > hy) hy = py;
		if (pz < lz) lz = pz; if (pz > hz) hz = pz;
	}
	int stack[LV_DEPTH * 8 + 8], sp = 0;
	stack[sp++] = 0;
	list->len = 0;
	while (sp > 0) {
		const LvNode *N = &T->nodes[stack[--sp]];
		double gx = lv_gap(N->cx, lx, hx), gy = lv_gap(N->cy, ly, hy), gz = lv_gap(N->cz, lz, hz);
		if (gx * gx + gy * gy + gz * gz > N->ropen2) {
			lv_push(list, N->cx, N->cy, N->cz, N->gm, N->eps, -1);
		} else if (N->count == 0) {
			for (int q = N->lo; q < N->hi; q++)
				lv_push(list, T->sx[q], T->sy[q], T->sz[q], T->sgm[q], T->se[q], T->idx[q]);
		} else {
			for (int c = N->count - 1; c >= 0; c--) stack[sp++] = N->first + c;
		}
	}
}

static void lv_group_eval(const LvTree *T, double *P, int g, const LvList *L, int want_phi) {
	const LvNode *Gn = &T->nodes[g];
	for (int b = Gn->lo; b < Gn->hi; b += LV_GROUP) {
		int k = Gn->hi - b < LV_GROUP ? Gn->hi - b : LV_GROUP;
		_Alignas(64) double tax[LV_GROUP + 2], tay[LV_GROUP + 2], taz[LV_GROUP + 2];
		double phi[LV_GROUP];
		int id[LV_GROUP];
		for (int a = 0; a < k; a++) {
			id[a] = T->idx[b + a];
			tax[a] = 0.0; tay[a] = 0.0; taz[a] = 0.0; phi[a] = 0.0;
		}
		tax[k] = 0.0; tay[k] = 0.0; taz[k] = 0.0;
		lv_accum_slice(T->sx + b, T->sy + b, T->sz + b, T->se + b, tax, tay, taz, 0, k,
			L->x, L->y, L->z, L->gm, L->e, L->len);
		if (want_phi) {
			for (int q = 0; q < L->len; q++) {
				double cx = L->x[q], cy = L->y[q], cz = L->z[q], gm = L->gm[q], eq = L->e[q];
				int lj = L->j[q];
				for (int a = 0; a < k; a++) {
					if (lj == id[a]) continue;
					double e = T->se[b + a];
					double s = e > eq ? e : eq;
					double dx = cx - T->sx[b + a], dy = cy - T->sy[b + a], dz = cz - T->sz[b + a];
					phi[a] -= gm / LV_SQRT(dx * dx + dy * dy + dz * dz + s * s);
				}
			}
		}
		for (int a = 0; a < k; a++) {
			double *p = P + LV_STRIDE * id[a];
			p[6] = tax[a]; p[7] = tay[a]; p[8] = taz[a];
			if (want_phi) p[11] = phi[a];
		}
	}
}

/* Hacker's Delight 64x64 bit-matrix transpose: source-row bit g -> group-row bit q. */
static inline void lv_transpose64(uint64_t A[64]) {
	uint64_t m = 0x00000000FFFFFFFFULL;
	for (int j = 32; j != 0; j >>= 1, m ^= (m << j)) {
		for (int k = 0; k < 64; k = (k + j + 1) & ~j) {
			uint64_t t = ((A[k] >> j) ^ A[k + j]) & m;
			A[k + j] ^= t;
			A[k] ^= (t << j);
		}
	}
}

typedef struct {
	_Alignas(64) double cx[LV_PBUF], cy[LV_PBUF], cz[LV_PBUF], gm[LV_PBUF], eq[LV_PBUF];
	_Alignas(64) uint64_t mask[LV_PBUF];
	int len, all_same_full;
} LvPBuf;

static inline void lv_flush_pbuf(LvPBuf *pb, int m, const int *goff,
		const double *tx, const double *ty, const double *tz, const double *te,
		double *tax, double *tay, double *taz, int tot_k) {
	int len = pb->len;
	if (len == 0) return;
	if (pb->all_same_full) {
		lv_accum_slice(tx, ty, tz, te, tax, tay, taz, 0, tot_k, pb->cx, pb->cy, pb->cz, pb->gm, pb->eq, len);
		pb->len = 0;
		pb->all_same_full = 1;
		return;
	}
	if (len < 64) memset(pb->mask + len, 0, sizeof(uint64_t) * (size_t)(64 - len));
	lv_transpose64(pb->mask);
	uint64_t full_bits = (len == 64) ? ~0ULL : ((1ULL << len) - 1ULL);
	_Alignas(64) double tcx[LV_PBUF], tcy[LV_PBUF], tcz[LV_PBUF], tgm[LV_PBUF], teq[LV_PBUF];
	int g = 0;
	while (g < m) {
		uint64_t bits = pb->mask[g];
		int g_end = g + 1;
		while (g_end < m && pb->mask[g_end] == bits) g_end++;
		if (bits) {
			if (bits == full_bits) {
				lv_accum_slice(tx, ty, tz, te, tax, tay, taz, goff[g], goff[g_end],
					pb->cx, pb->cy, pb->cz, pb->gm, pb->eq, len);
			} else {
				int cnt = 0;
				uint64_t b = bits;
				while (b) {
					int q = __builtin_ctzll(b);
					b &= b - 1;
					tcx[cnt] = pb->cx[q]; tcy[cnt] = pb->cy[q]; tcz[cnt] = pb->cz[q];
					tgm[cnt] = pb->gm[q]; teq[cnt] = pb->eq[q];
					cnt++;
				}
				lv_accum_slice(tx, ty, tz, te, tax, tay, taz, goff[g], goff[g_end],
					tcx, tcy, tcz, tgm, teq, cnt);
			}
		}
		g = g_end;
	}
	pb->len = 0;
	pb->all_same_full = 1;
}

static void lv_collect_super(const LvTree *T, int nd, int *groups, int *ng,
		LvSuperGroup *sgs, int *nsg) {
	const LvNode *N = &T->nodes[nd];
	int pts = N->hi - N->lo;
	if (pts <= LV_GROUP || N->count == 0) {
		int start = *ng;
		groups[(*ng)++] = nd;
		sgs[(*nsg)++] = (LvSuperGroup){ start, 1 };
		return;
	}
	if (pts <= LV_SUPER_PTS) {
		int start = *ng;
		int stack[512], sp = 0;
		stack[sp++] = nd;
		int cnt = 0;
		while (sp > 0) {
			int cur = stack[--sp];
			const LvNode *C = &T->nodes[cur];
			if (C->hi - C->lo <= LV_GROUP || C->count == 0) {
				if (cnt < LV_SUPER_MG) groups[start + cnt] = cur;
				cnt++;
			} else {
				for (int c = C->count - 1; c >= 0; c--) stack[sp++] = C->first + c;
			}
		}
		if (cnt <= LV_SUPER_MG) {
			*ng = start + cnt;
			sgs[(*nsg)++] = (LvSuperGroup){ start, cnt };
			return;
		}
	}
	for (int c = 0; c < N->count; c++)
		lv_collect_super(T, N->first + c, groups, ng, sgs, nsg);
}

typedef struct {
	const LvTree *T;
	double *P;
	const int *groups;
	const LvSuperGroup *sgs;
	int nsg, want_phi;
	atomic_int next;
	atomic_int failed;
} LvForces;

static void lv_worker_body(void *arg, size_t worker_id) {
	(void)worker_id;
	LvForces *F = (LvForces *)arg;
	const LvTree *T = F->T;
	const LvNode *nodes = T->nodes;
	const double *sx = T->sx, *sy = T->sy, *sz = T->sz, *sgm = T->sgm, *se = T->se;
	double *P = F->P;

	LvList L;
	memset(&L, 0, sizeof L);

	_Alignas(64) double tax[LV_SUPER_PTS + 8], tay[LV_SUPER_PTS + 8], taz[LV_SUPER_PTS + 8];
	_Alignas(64) double glx[LV_SUPER_MG + 2], ghx[LV_SUPER_MG + 2];
	_Alignas(64) double gly[LV_SUPER_MG + 2], ghy[LV_SUPER_MG + 2];
	_Alignas(64) double glz[LV_SUPER_MG + 2], ghz[LV_SUPER_MG + 2];
	int goff[LV_SUPER_MG + 1];
	LvPBuf pb;

	for (;;) {
		int si = atomic_fetch_add_explicit(&F->next, 1, memory_order_relaxed);
		if (si >= F->nsg) break;
		LvSuperGroup sg = F->sgs[si];
		int m = sg.g_count;
		int first_grp = F->groups[sg.g_start];
		int base_lo = nodes[first_grp].lo;
		int last_hi = nodes[F->groups[sg.g_start + m - 1]].hi;
		int tot_k = last_hi - base_lo;

		if (F->want_phi || tot_k > LV_SUPER_PTS) {
			for (int g = 0; g < m; g++) {
				int node = F->groups[sg.g_start + g];
				lv_walk_list(T, node, &L);
				if (L.failed) { atomic_store(&F->failed, 1); goto done; }
				lv_group_eval(T, P, node, &L, F->want_phi);
			}
			continue;
		}

		double ulx = 1e300, uly = 1e300, ulz = 1e300, uhx = -1e300, uhy = -1e300, uhz = -1e300;
		for (int g = 0; g < m; g++) {
			const LvNode *Gn = &nodes[F->groups[sg.g_start + g]];
			int lo = Gn->lo, hi = Gn->hi;
			goff[g] = lo - base_lo;
			double lx = sx[lo], ly = sy[lo], lz = sz[lo], hx = lx, hy = ly, hz = lz;
			for (int q = lo + 1; q < hi; q++) {
				double px = sx[q], py = sy[q], pz = sz[q];
				if (px < lx) lx = px; if (px > hx) hx = px;
				if (py < ly) ly = py; if (py > hy) hy = py;
				if (pz < lz) lz = pz; if (pz > hz) hz = pz;
			}
			glx[g] = lx; ghx[g] = hx; gly[g] = ly; ghy[g] = hy; glz[g] = lz; ghz[g] = hz;
			if (lx < ulx) ulx = lx; if (hx > uhx) uhx = hx;
			if (ly < uly) uly = ly; if (hy > uhy) uhy = hy;
			if (lz < ulz) ulz = lz; if (hz > uhz) uhz = hz;
		}
		goff[m] = tot_k;
		if (m & 1) {
			glx[m] = glx[m - 1]; ghx[m] = ghx[m - 1];
			gly[m] = gly[m - 1]; ghy[m] = ghy[m - 1];
			glz[m] = glz[m - 1]; ghz[m] = ghz[m - 1];
		}

		const double *tx = sx + base_lo, *ty = sy + base_lo, *tz = sz + base_lo, *te = se + base_lo;
		memset(tax, 0, sizeof(double) * (size_t)(tot_k + 2));
		memset(tay, 0, sizeof(double) * (size_t)(tot_k + 2));
		memset(taz, 0, sizeof(double) * (size_t)(tot_k + 2));

		pb.len = 0;
		pb.all_same_full = 1;
		uint64_t all_mask = (m == 64) ? ~0ULL : ((1ULL << m) - 1ULL);

		typedef struct { int nd; uint64_t mask; } Frame;
		Frame stack[LV_DEPTH * 8 + 8];
		int sp = 0;
		stack[sp++] = (Frame){ 0, all_mask };
#ifdef __aarch64__
		const float64x2_t vzero = vdupq_n_f64(0.0);
#endif

		while (sp > 0) {
			Frame fr = stack[--sp];
			const LvNode *N = &nodes[fr.nd];
			uint64_t act = fr.mask, acc = 0;
			double cx = N->cx, cy = N->cy, cz = N->cz, rop = N->ropen2;
			/* O(1) outer union-box accept and O(1) inner max-distance reject skip per-group checks. */
			double ugx = lv_gap(cx, ulx, uhx), ugy = lv_gap(cy, uly, uhy), ugz = lv_gap(cz, ulz, uhz);
			if (ugx * ugx + ugy * ugy + ugz * ugz > rop) {
				acc = act;
			} else {
				double mxl = fabs(cx - ulx), mxh = fabs(cx - uhx), mx = mxl > mxh ? mxl : mxh;
				double myl = fabs(cy - uly), myh = fabs(cy - uhy), my = myl > myh ? myl : myh;
				double mzl = fabs(cz - ulz), mzh = fabs(cz - uhz), mz = mzl > mzh ? mzl : mzh;
				if (mx * mx + my * my + mz * mz > rop) {
#ifdef __aarch64__
					float64x2_t vcx = vdupq_n_f64(cx), vcy = vdupq_n_f64(cy), vcz = vdupq_n_f64(cz);
					float64x2_t vrop = vdupq_n_f64(rop);
					uint64_t rem = act;
					while (rem) {
						int g = __builtin_ctzll(rem);
						int pair = g & ~1;
						uint64_t pbits = rem & (3ULL << pair);
						rem &= ~(3ULL << pair);
						float64x2_t gx = vmaxq_f64(vzero, vmaxq_f64(vsubq_f64(vld1q_f64(glx + pair), vcx), vsubq_f64(vcx, vld1q_f64(ghx + pair))));
						float64x2_t gy = vmaxq_f64(vzero, vmaxq_f64(vsubq_f64(vld1q_f64(gly + pair), vcy), vsubq_f64(vcy, vld1q_f64(ghy + pair))));
						float64x2_t gz = vmaxq_f64(vzero, vmaxq_f64(vsubq_f64(vld1q_f64(glz + pair), vcz), vsubq_f64(vcz, vld1q_f64(ghz + pair))));
						float64x2_t d2 = vaddq_f64(vaddq_f64(vmulq_f64(gx, gx), vmulq_f64(gy, gy)), vmulq_f64(gz, gz));
						uint64x2_t cmp = vcgtq_f64(d2, vrop);
						uint64_t ok = (vgetq_lane_u64(cmp, 0) & 1ULL) | ((vgetq_lane_u64(cmp, 1) & 1ULL) << 1);
						acc |= (ok << pair) & pbits;
					}
#else
					uint64_t rem = act;
					while (rem) {
						int g = __builtin_ctzll(rem); rem &= rem - 1;
						double gx = lv_gap(cx, glx[g], ghx[g]), gy = lv_gap(cy, gly[g], ghy[g]), gz = lv_gap(cz, glz[g], ghz[g]);
						if (gx * gx + gy * gy + gz * gz > rop) acc |= 1ULL << g;
					}
#endif
				}
			}

			uint64_t open = act & ~acc;
			if (acc) {
				if (pb.len == LV_PBUF) lv_flush_pbuf(&pb, m, goff, tx, ty, tz, te, tax, tay, taz, tot_k);
				int b = pb.len++;
				pb.cx[b] = cx; pb.cy[b] = cy; pb.cz[b] = cz; pb.gm[b] = N->gm; pb.eq[b] = N->eps;
				pb.mask[b] = acc;
				if (acc != all_mask) pb.all_same_full = 0;
			}
			if (open) {
				if (N->count == 0) {
					int nq = N->hi - N->lo;
					if (pb.len + nq > LV_PBUF) lv_flush_pbuf(&pb, m, goff, tx, ty, tz, te, tax, tay, taz, tot_k);
					if (nq <= LV_PBUF) {
						int b = pb.len;
						memcpy(pb.cx + b, sx + N->lo, sizeof(double) * (size_t)nq);
						memcpy(pb.cy + b, sy + N->lo, sizeof(double) * (size_t)nq);
						memcpy(pb.cz + b, sz + N->lo, sizeof(double) * (size_t)nq);
						memcpy(pb.gm + b, sgm + N->lo, sizeof(double) * (size_t)nq);
						memcpy(pb.eq + b, se + N->lo, sizeof(double) * (size_t)nq);
						for (int q = 0; q < nq; q++) pb.mask[b + q] = open;
						pb.len = b + nq;
						if (open != all_mask) pb.all_same_full = 0;
					} else {
						lv_flush_pbuf(&pb, m, goff, tx, ty, tz, te, tax, tay, taz, tot_k);
						uint64_t mk = open;
						while (mk) {
							int g = __builtin_ctzll(mk); mk &= mk - 1;
							lv_accum_slice(tx, ty, tz, te, tax, tay, taz, goff[g], goff[g + 1],
								sx + N->lo, sy + N->lo, sz + N->lo, sgm + N->lo, se + N->lo, nq);
						}
					}
				} else {
					int first = N->first;
					for (int c = N->count - 1; c >= 0; c--) stack[sp++] = (Frame){ first + c, open };
				}
			}
		}

		lv_flush_pbuf(&pb, m, goff, tx, ty, tz, te, tax, tay, taz, tot_k);
		for (int a = 0; a < tot_k; a++) {
			double *p = P + LV_STRIDE * T->idx[base_lo + a];
			p[6] = tax[a]; p[7] = tay[a]; p[8] = taz[a];
		}
	}
done:
	free(L.x); free(L.y); free(L.z); free(L.gm); free(L.e); free(L.j);
}

static int lv_forces(double *P, int n, double theta, double G, int want_phi, int threads) {
	LvTree T;
	memset(&T, 0, sizeof T);
	lv_build(&T, P, n, theta, G, threads);
	if (T.failed) { lv_free(&T); return 0; }
	int *groups = T.owns_ws ? g_lv_ws.groups : (int *)malloc(sizeof(int) * (size_t)T.nn);
	LvSuperGroup *sgs = T.owns_ws ? (LvSuperGroup *)g_lv_ws.sgs : (LvSuperGroup *)malloc(sizeof(LvSuperGroup) * (size_t)T.nn);
	if (!groups || !sgs) {
		if (!T.owns_ws) { free(groups); free(sgs); }
		lv_free(&T);
		return 0;
	}
	int ng = 0, nsg = 0;
	lv_collect_super(&T, 0, groups, &ng, sgs, &nsg);
	LvForces F;
	F.T = &T; F.P = P; F.groups = groups; F.sgs = sgs; F.nsg = nsg; F.want_phi = want_phi;
	atomic_init(&F.next, 0);
	atomic_init(&F.failed, 0);
	int nt = threads > 0 ? threads : worker_cores();
	if (nt > 64) nt = 64;
	if (nt > nsg) nt = nsg;
	if (nt < 1) nt = 1;
	worker_parallel_for(nt, lv_worker_body, &F);
	if (!T.owns_ws) { free(groups); free(sgs); }
	lv_free(&T);
	return atomic_load(&F.failed) ? 0 : nt;
}

typedef struct {
	double *P;
	unsigned char *draw;
	int n, nt;
	double h, dt;
} LvStepCtx;

static void lv_drift_fn(void *arg, size_t wid) {
	LvStepCtx *C = (LvStepCtx *)arg;
	int lo = (int)((long long)C->n * (long long)wid / C->nt);
	int hi = (int)((long long)C->n * (long long)(wid + 1) / C->nt);
	double h = C->h, dt = C->dt;
	for (int i = lo; i < hi; i++) {
		double *p = C->P + LV_STRIDE * i;
		p[3] += p[6] * h; p[4] += p[7] * h; p[5] += p[8] * h;
		p[0] += p[3] * dt; p[1] += p[4] * dt; p[2] += p[5] * dt;
	}
}

static void lv_kick_fn(void *arg, size_t wid) {
	LvStepCtx *C = (LvStepCtx *)arg;
	int lo = (int)((long long)C->n * (long long)wid / C->nt);
	int hi = (int)((long long)C->n * (long long)(wid + 1) / C->nt);
	double h = C->h;
	for (int i = lo; i < hi; i++) {
		double *p = C->P + LV_STRIDE * i;
		p[3] += p[6] * h; p[4] += p[7] * h; p[5] += p[8] * h;
	}
}

static void lv_pack_draw_fn(void *arg, size_t wid) {
	LvStepCtx *C = (LvStepCtx *)arg;
	int lo = (int)((long long)C->n * (long long)wid / C->nt);
	int hi = (int)((long long)C->n * (long long)(wid + 1) / C->nt);
	for (int i = lo; i < hi; i++) {
		const double *p = C->P + LV_STRIDE * i;
		float xyz[3] = { (float)p[0], (float)p[1], (float)p[2] };
		memcpy(C->draw + 4 * sizeof(float) * (size_t)i, xyz, sizeof xyz);
	}
}

void astrarium_galaxy_live(double *A) {
	if (!kernel_count(A[1]) || !kernel_count(A[2]) || !kernel_count(A[8]) || !kernel_count(A[9])) return;
	int n = (int)A[1], k = (int)A[2], nl = (int)A[8];
	double dt = A[3], theta = A[4], G = A[5], h = 0.5 * dt;
	int want_phi = A[7] != 0.0, threads = (int)A[9];
	double *P = A + LV_HDR;
	long long need = LV_HDR + (long long)LV_STRIDE * n + 2LL * nl;
	if (n <= 0 || nl > n || need != A[0]) return;
	int nt = threads > 0 ? threads : worker_cores();
	if (nt > 64) nt = 64;
	if (nt < 1) nt = 1;
	int used = 1;
	if (A[6] == 0.0) {
		used = lv_forces(P, n, theta, G, want_phi, threads);
		if (!used) { A[2] = 0.0; A[9] = -1.0; return; }
		A[6] = 1.0;
	}
	LvStepCtx sc = { P, NULL, n, nt, h, dt };
	for (int s = 0; s < k; s++) {
		if (n >= 4096 && nt > 1) worker_parallel_for(nt, lv_drift_fn, &sc);
		else {
			for (int i = 0; i < n; i++) {
				double *p = P + LV_STRIDE * i;
				p[3] += p[6] * h; p[4] += p[7] * h; p[5] += p[8] * h;
				p[0] += p[3] * dt; p[1] += p[4] * dt; p[2] += p[5] * dt;
			}
		}
		used = lv_forces(P, n, theta, G, want_phi, threads);
		if (!used) { A[2] = (double)s; A[6] = 0.0; A[9] = -1.0; return; }
		if (n >= 4096 && nt > 1) worker_parallel_for(nt, lv_kick_fn, &sc);
		else {
			for (int i = 0; i < n; i++) {
				double *p = P + LV_STRIDE * i;
				p[3] += p[6] * h; p[4] += p[7] * h; p[5] += p[8] * h;
			}
		}
	}
	A[9] = (double)used;
	unsigned char *draw = (unsigned char *)(P + LV_STRIDE * n);
	if (nl >= 4096 && nt > 1) {
		LvStepCtx dc = { P, draw, nl, nt, 0.0, 0.0 };
		worker_parallel_for(nt, lv_pack_draw_fn, &dc);
	} else {
		for (int i = 0; i < nl; i++) {
			float xyz[3] = {(float)P[LV_STRIDE * i], (float)P[LV_STRIDE * i + 1], (float)P[LV_STRIDE * i + 2]};
			memcpy(draw + 4 * sizeof(float) * (size_t)i, xyz, sizeof xyz);
		}
	}
}
