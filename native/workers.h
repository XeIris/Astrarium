#ifndef ASTRARIUM_WORKERS_H
#define ASTRARIUM_WORKERS_H

#include <stddef.h>

#ifdef _WIN32
#include <windows.h>

typedef HANDLE WorkerThread;
typedef LPTHREAD_START_ROUTINE WorkerFunction;
#define WORKER_RETURN DWORD WINAPI
#define WORKER_DONE 0

static inline int worker_start(WorkerThread *thread, WorkerFunction function, void *data) {
	*thread = CreateThread(NULL, 0, function, data, 0, NULL);
	return *thread != NULL;
}

static inline void worker_join(WorkerThread thread) {
	WaitForSingleObject(thread, INFINITE);
	CloseHandle(thread);
}

static inline int worker_cores(void) {
	SYSTEM_INFO info;
	GetSystemInfo(&info);
	return info.dwNumberOfProcessors > 0 ? (int)info.dwNumberOfProcessors : 1;
}
#else
#include <pthread.h>
#include <unistd.h>

typedef pthread_t WorkerThread;
typedef void *(*WorkerFunction)(void *);
#define WORKER_RETURN void *
#define WORKER_DONE NULL

static inline int worker_start(WorkerThread *thread, WorkerFunction function, void *data) {
	return pthread_create(thread, NULL, function, data) == 0;
}

static inline void worker_join(WorkerThread thread) {
	pthread_join(thread, NULL);
}

static inline int worker_cores(void) {
	long count = sysconf(_SC_NPROCESSORS_ONLN);
	return count > 0 ? (int)count : 1;
}
#endif

typedef void (*WorkerTaskFn)(void *ctx, size_t index);

void worker_parallel_for(int count, WorkerTaskFn fn, void *ctx);
void worker_pool_shutdown(void);

#ifdef ASTRARIUM_WORKERS_IMPL
#if !defined(_WIN32)
#include <stdatomic.h>

/* Single shared persistent pool across all native kernels: avoids per-step
 * pthread_create/join overhead and macOS GCD USER_INTERACTIVE P-core throttling
 * so all Super and Efficiency cores run together. */
#define WORKER_POOL_MAX 64

typedef struct {
	pthread_mutex_t mu;
	pthread_cond_t cv_go;
	pthread_cond_t cv_done;
	pthread_t threads[WORKER_POOL_MAX];
	int nthreads;
	int active_workers;
	int remaining;
	int shutdown;
	unsigned long long gen;
	WorkerTaskFn fn;
	void *ctx;
	atomic_int busy;
} WorkerPool;

static WorkerPool g_worker_pool = {
	.mu = PTHREAD_MUTEX_INITIALIZER,
	.cv_go = PTHREAD_COND_INITIALIZER,
	.cv_done = PTHREAD_COND_INITIALIZER,
	.nthreads = 0,
	.active_workers = 0,
	.remaining = 0,
	.shutdown = 0,
	.gen = 0,
	.fn = NULL,
	.ctx = NULL,
	.busy = 0
};

static void *worker_pool_main(void *arg) {
	size_t id = (size_t)arg;
	unsigned long long seen = 0;
	pthread_mutex_lock(&g_worker_pool.mu);
	for (;;) {
		while (g_worker_pool.gen == seen && !g_worker_pool.shutdown) {
			pthread_cond_wait(&g_worker_pool.cv_go, &g_worker_pool.mu);
		}
		if (g_worker_pool.shutdown) break;
		seen = g_worker_pool.gen;
		if ((int)id <= g_worker_pool.active_workers) {
			WorkerTaskFn fn = g_worker_pool.fn;
			void *ctx = g_worker_pool.ctx;
			pthread_mutex_unlock(&g_worker_pool.mu);
			fn(ctx, id);
			pthread_mutex_lock(&g_worker_pool.mu);
			if (--g_worker_pool.remaining == 0) {
				pthread_cond_signal(&g_worker_pool.cv_done);
			}
		}
	}
	pthread_mutex_unlock(&g_worker_pool.mu);
	return NULL;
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
	pthread_mutex_lock(&g_worker_pool.mu);
	if (g_worker_pool.shutdown) {
		pthread_mutex_unlock(&g_worker_pool.mu);
		atomic_store(&g_worker_pool.busy, 0);
		for (int i = 0; i < count; i++) fn(ctx, (size_t)i);
		return;
	}
	while (g_worker_pool.nthreads < bg) {
		int id = g_worker_pool.nthreads + 1;
		pthread_t t;
		pthread_attr_t attr;
		pthread_attr_init(&attr);
		/* macOS worker default stack is 512 KB; 1 MB keeps L1-resident scratch safe. */
		pthread_attr_setstacksize(&attr, 1024 * 1024);
		int rc = pthread_create(&t, &attr, worker_pool_main, (void *)(size_t)id);
		pthread_attr_destroy(&attr);
		if (rc != 0) break;
		g_worker_pool.threads[id - 1] = t;
		g_worker_pool.nthreads = id;
	}
	int run_bg = bg < g_worker_pool.nthreads ? bg : g_worker_pool.nthreads;
	g_worker_pool.fn = fn;
	g_worker_pool.ctx = ctx;
	g_worker_pool.active_workers = run_bg;
	g_worker_pool.remaining = run_bg;
	g_worker_pool.gen++;
	if (run_bg > 0) pthread_cond_broadcast(&g_worker_pool.cv_go);
	pthread_mutex_unlock(&g_worker_pool.mu);

	fn(ctx, 0);
	for (int i = run_bg + 1; i < count; i++) fn(ctx, (size_t)i);

	if (run_bg > 0) {
		pthread_mutex_lock(&g_worker_pool.mu);
		while (g_worker_pool.remaining > 0) {
			pthread_cond_wait(&g_worker_pool.cv_done, &g_worker_pool.mu);
		}
		pthread_mutex_unlock(&g_worker_pool.mu);
	}
	atomic_store(&g_worker_pool.busy, 0);
}

void worker_pool_shutdown(void) {
	pthread_mutex_lock(&g_worker_pool.mu);
	g_worker_pool.shutdown = 1;
	int n = g_worker_pool.nthreads;
	g_worker_pool.nthreads = 0;
	pthread_cond_broadcast(&g_worker_pool.cv_go);
	pthread_mutex_unlock(&g_worker_pool.mu);
	for (int i = 0; i < n; i++) pthread_join(g_worker_pool.threads[i], NULL);
}
#else
typedef struct {
	WorkerTaskFn fn;
	void *ctx;
	size_t index;
} WorkerTaskArg;

static WORKER_RETURN worker_task_trampoline(void *arg) {
	WorkerTaskArg *a = (WorkerTaskArg *)arg;
	a->fn(a->ctx, a->index);
	return WORKER_DONE;
}

void worker_parallel_for(int count, WorkerTaskFn fn, void *ctx) {
	if (count <= 0) return;
	if (count == 1) { fn(ctx, 0); return; }
	int cap = count > 64 ? 64 : count;
	WorkerThread threads[64];
	WorkerTaskArg args[64];
	int started[64];
	for (int i = 1; i < cap; i++) {
		args[i].fn = fn; args[i].ctx = ctx; args[i].index = (size_t)i;
		started[i] = worker_start(&threads[i], worker_task_trampoline, &args[i]);
	}
	fn(ctx, 0);
	for (int i = 1; i < cap; i++) {
		if (started[i]) worker_join(threads[i]);
		else fn(ctx, (size_t)i);
	}
	for (int i = cap; i < count; i++) fn(ctx, (size_t)i);
}

void worker_pool_shutdown(void) {}
#endif
#endif

#endif
