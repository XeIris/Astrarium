#ifndef ASTRARIUM_WORKERS_H
#define ASTRARIUM_WORKERS_H

#include <stddef.h>
#include <stdint.h>

#define WORKER_POOL_MAX 64

#ifdef _WIN32
#ifndef _WIN32_WINNT
#define _WIN32_WINNT 0x0600
#endif
#ifndef WIN32_LEAN_AND_MEAN
#define WIN32_LEAN_AND_MEAN
#endif
#ifndef NOMINMAX
#define NOMINMAX
#endif
#include <windows.h>

static inline int worker_cores(void) {
	SYSTEM_INFO info;
	GetSystemInfo(&info);
	return info.dwNumberOfProcessors > 0 ? (int)info.dwNumberOfProcessors : 1;
}
#else
#if !defined(__APPLE__) && !defined(_POSIX_C_SOURCE)
#define _POSIX_C_SOURCE 200809L
#endif
#include <pthread.h>
#include <unistd.h>

static inline int worker_cores(void) {
	long count = sysconf(_SC_NPROCESSORS_ONLN);
	return count > 0 ? (int)count : 1;
}
#endif

typedef void (*WorkerTaskFn)(void *ctx, size_t index);

void worker_pool_init(void);
void worker_parallel_for(int count, WorkerTaskFn fn, void *ctx);
void worker_pool_shutdown(void);

#ifdef ASTRARIUM_WORKERS_IMPL
#include <stdatomic.h>

#ifdef _WIN32
#include <process.h>
typedef SRWLOCK wp_mutex_t;
typedef CONDITION_VARIABLE wp_cond_t;
typedef HANDLE wp_thread_t;
#define WP_MUTEX_INIT SRWLOCK_INIT
#define WP_COND_INIT CONDITION_VARIABLE_INIT
static inline void wp_lock(wp_mutex_t *m) { AcquireSRWLockExclusive(m); }
static inline void wp_unlock(wp_mutex_t *m) { ReleaseSRWLockExclusive(m); }
static inline void wp_wait(wp_cond_t *c, wp_mutex_t *m) { SleepConditionVariableSRW(c, m, INFINITE, 0); }
static inline void wp_broadcast(wp_cond_t *c) { WakeAllConditionVariable(c); }
static inline void wp_join(wp_thread_t t) { WaitForSingleObject(t, INFINITE); CloseHandle(t); }
#else
typedef pthread_mutex_t wp_mutex_t;
typedef pthread_cond_t wp_cond_t;
typedef pthread_t wp_thread_t;
#define WP_MUTEX_INIT PTHREAD_MUTEX_INITIALIZER
#define WP_COND_INIT PTHREAD_COND_INITIALIZER
static inline void wp_lock(wp_mutex_t *m) { pthread_mutex_lock(m); }
static inline void wp_unlock(wp_mutex_t *m) { pthread_mutex_unlock(m); }
static inline void wp_wait(wp_cond_t *c, wp_mutex_t *m) { pthread_cond_wait(c, m); }
static inline void wp_broadcast(wp_cond_t *c) { pthread_cond_broadcast(c); }
static inline void wp_join(wp_thread_t t) { pthread_join(t, NULL); }
#endif

/* Single shared persistent pool across all native kernels: avoids per-step
 * thread create/join overhead and macOS GCD USER_INTERACTIVE P-core throttling
 * so all Performance and Efficiency cores run together. */
typedef struct {
	wp_mutex_t mu;
	wp_cond_t cv_go;
	wp_cond_t cv_done;
	wp_thread_t threads[WORKER_POOL_MAX];
	int nthreads;
	int active_workers;
	int active_dispatch;
	int remaining;
	int shutdown;
	unsigned long long gen;
	WorkerTaskFn fn;
	void *ctx;
	atomic_int busy;
} WorkerPool;

static WorkerPool g_worker_pool = {
	.mu = WP_MUTEX_INIT,
	.cv_go = WP_COND_INIT,
	.cv_done = WP_COND_INIT,
	.nthreads = 0,
	.active_workers = 0,
	.active_dispatch = 0,
	.remaining = 0,
	.shutdown = 0,
	.gen = 0,
	.fn = NULL,
	.ctx = NULL,
	.busy = 0
};

static void worker_pool_loop(size_t id) {
	unsigned long long seen = 0;
	wp_lock(&g_worker_pool.mu);
	for (;;) {
		while (g_worker_pool.gen == seen && !g_worker_pool.shutdown) {
			wp_wait(&g_worker_pool.cv_go, &g_worker_pool.mu);
		}
		if (g_worker_pool.gen != seen) {
			seen = g_worker_pool.gen;
			if ((int)id <= g_worker_pool.active_workers) {
				WorkerTaskFn fn = g_worker_pool.fn;
				void *ctx = g_worker_pool.ctx;
				wp_unlock(&g_worker_pool.mu);
				fn(ctx, id);
				wp_lock(&g_worker_pool.mu);
				if (--g_worker_pool.remaining == 0) {
					wp_broadcast(&g_worker_pool.cv_done);
				}
			}
		} else if (g_worker_pool.shutdown) {
			break;
		}
	}
	wp_unlock(&g_worker_pool.mu);
}

#ifdef _WIN32
static unsigned __stdcall worker_pool_main(void *arg) {
	worker_pool_loop((size_t)(uintptr_t)arg);
	return 0;
}

static int wp_spawn(wp_thread_t *out, int id) {
	/* _beginthreadex keeps CRT TLS clean across heap calls; reserve 1 MB without upfront commit. */
	uintptr_t h = _beginthreadex(NULL, 1024 * 1024, worker_pool_main,
		(void *)(uintptr_t)id, STACK_SIZE_PARAM_IS_A_RESERVATION, NULL);
	if (!h) return 0;
	*out = (HANDLE)h;
	return 1;
}
#else
static void *worker_pool_main(void *arg) {
	worker_pool_loop((size_t)(uintptr_t)arg);
	return NULL;
}

static int wp_spawn(wp_thread_t *out, int id) {
	pthread_attr_t attr;
	int have_attr = (pthread_attr_init(&attr) == 0);
	/* macOS worker default stack is 512 KB; 1 MB keeps scratch frames safe. */
	if (have_attr) pthread_attr_setstacksize(&attr, 1024 * 1024);
	int rc = pthread_create(out, have_attr ? &attr : NULL, worker_pool_main, (void *)(uintptr_t)id);
	if (have_attr) pthread_attr_destroy(&attr);
	return rc == 0;
}
#endif

void worker_pool_init(void) {
	wp_lock(&g_worker_pool.mu);
	g_worker_pool.shutdown = 0;
	wp_unlock(&g_worker_pool.mu);
}

void worker_parallel_for(int count, WorkerTaskFn fn, void *ctx) {
	if (count <= 0) return;
	if (count == 1) { fn(ctx, 0); return; }
	int want = count > WORKER_POOL_MAX ? WORKER_POOL_MAX : count;
	int expected = 0;
	if (!atomic_compare_exchange_strong(&g_worker_pool.busy, &expected, 1)) {
		for (int i = 0; i < count; i++) fn(ctx, (size_t)i);
		return;
	}
	int bg = want - 1;
	wp_lock(&g_worker_pool.mu);
	if (g_worker_pool.shutdown) {
		wp_unlock(&g_worker_pool.mu);
		atomic_store(&g_worker_pool.busy, 0);
		for (int i = 0; i < count; i++) fn(ctx, (size_t)i);
		return;
	}
	while (g_worker_pool.nthreads < bg) {
		int id = g_worker_pool.nthreads + 1;
		wp_thread_t t;
		if (!wp_spawn(&t, id)) break;
		g_worker_pool.threads[id - 1] = t;
		g_worker_pool.nthreads = id;
	}
	int run_bg = bg < g_worker_pool.nthreads ? bg : g_worker_pool.nthreads;
	g_worker_pool.fn = fn;
	g_worker_pool.ctx = ctx;
	g_worker_pool.active_workers = run_bg;
	g_worker_pool.active_dispatch = 1;
	g_worker_pool.remaining = run_bg;
	if (run_bg > 0) {
		g_worker_pool.gen++;
		wp_broadcast(&g_worker_pool.cv_go);
	}
	wp_unlock(&g_worker_pool.mu);

	fn(ctx, 0);
	for (int i = run_bg + 1; i < count; i++) fn(ctx, (size_t)i);

	wp_lock(&g_worker_pool.mu);
	while (g_worker_pool.remaining > 0) {
		wp_wait(&g_worker_pool.cv_done, &g_worker_pool.mu);
	}
	g_worker_pool.active_workers = 0;
	g_worker_pool.active_dispatch = 0;
	wp_broadcast(&g_worker_pool.cv_done);
	wp_unlock(&g_worker_pool.mu);
	atomic_store(&g_worker_pool.busy, 0);
}

void worker_pool_shutdown(void) {
	wp_thread_t joined[WORKER_POOL_MAX];
	wp_lock(&g_worker_pool.mu);
	/* Wait for any background-thread dispatch to finish before tearing down workers. */
	while (g_worker_pool.active_dispatch > 0 || g_worker_pool.remaining > 0) {
		wp_wait(&g_worker_pool.cv_done, &g_worker_pool.mu);
	}
	/* Keep shutdown latched so a late caller cannot respawn threads after teardown. */
	g_worker_pool.shutdown = 1;
	int n = g_worker_pool.nthreads;
	for (int i = 0; i < n; i++) joined[i] = g_worker_pool.threads[i];
	g_worker_pool.nthreads = 0;
	wp_broadcast(&g_worker_pool.cv_go);
	wp_unlock(&g_worker_pool.mu);
	for (int i = 0; i < n; i++) wp_join(joined[i]);
}
#endif

#endif
