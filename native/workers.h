#ifndef ASTRARIUM_WORKERS_H
#define ASTRARIUM_WORKERS_H

#include <stddef.h>
#include <stdint.h>

#define WORKER_POOL_MAX 64

#ifdef _WIN32
#include <windows.h>

static inline int worker_cores(void) {
	SYSTEM_INFO info;
	GetSystemInfo(&info);
	return info.dwNumberOfProcessors > 0 ? (int)info.dwNumberOfProcessors : 1;
}
#else
#include <pthread.h>
#include <unistd.h>

static inline int worker_cores(void) {
	long count = sysconf(_SC_NPROCESSORS_ONLN);
	return count > 0 ? (int)count : 1;
}
#endif

typedef void (*WorkerTaskFn)(void *ctx, size_t index);

void worker_parallel_for(int count, WorkerTaskFn fn, void *ctx);
void worker_pool_shutdown(void);

#ifdef ASTRARIUM_WORKERS_IMPL
#include <stdatomic.h>

/* Single shared persistent pool across all native kernels: avoids per-step
 * thread create/join overhead and macOS GCD USER_INTERACTIVE P-core throttling
 * so all Performance and Efficiency cores run together. */
#if !defined(_WIN32)
typedef struct {
	pthread_mutex_t mu;
	pthread_cond_t cv_go;
	pthread_cond_t cv_done;
	pthread_t threads[WORKER_POOL_MAX];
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
	.mu = PTHREAD_MUTEX_INITIALIZER,
	.cv_go = PTHREAD_COND_INITIALIZER,
	.cv_done = PTHREAD_COND_INITIALIZER,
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

static void *worker_pool_main(void *arg) {
	size_t id = (size_t)(uintptr_t)arg;
	unsigned long long seen = 0;
	pthread_mutex_lock(&g_worker_pool.mu);
	for (;;) {
		while (g_worker_pool.gen == seen && !g_worker_pool.shutdown) {
			pthread_cond_wait(&g_worker_pool.cv_go, &g_worker_pool.mu);
		}
		if (g_worker_pool.gen != seen) {
			seen = g_worker_pool.gen;
			if ((int)id <= g_worker_pool.active_workers) {
				WorkerTaskFn fn = g_worker_pool.fn;
				void *ctx = g_worker_pool.ctx;
				pthread_mutex_unlock(&g_worker_pool.mu);
				fn(ctx, id);
				pthread_mutex_lock(&g_worker_pool.mu);
				if (--g_worker_pool.remaining == 0) {
					pthread_cond_broadcast(&g_worker_pool.cv_done);
				}
			}
		} else if (g_worker_pool.shutdown) {
			break;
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
		/* macOS worker default stack is 512 KB; 1 MB keeps scratch frames safe. */
		pthread_attr_setstacksize(&attr, 1024 * 1024);
		int rc = pthread_create(&t, &attr, worker_pool_main, (void *)(uintptr_t)id);
		pthread_attr_destroy(&attr);
		if (rc != 0) break;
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
		pthread_cond_broadcast(&g_worker_pool.cv_go);
	}
	pthread_mutex_unlock(&g_worker_pool.mu);

	fn(ctx, 0);
	for (int i = run_bg + 1; i < count; i++) fn(ctx, (size_t)i);

	pthread_mutex_lock(&g_worker_pool.mu);
	while (g_worker_pool.remaining > 0) {
		pthread_cond_wait(&g_worker_pool.cv_done, &g_worker_pool.mu);
	}
	g_worker_pool.active_workers = 0;
	g_worker_pool.active_dispatch = 0;
	pthread_cond_broadcast(&g_worker_pool.cv_done);
	pthread_mutex_unlock(&g_worker_pool.mu);
	atomic_store(&g_worker_pool.busy, 0);
}

void worker_pool_shutdown(void) {
	pthread_t joined[WORKER_POOL_MAX];
	pthread_mutex_lock(&g_worker_pool.mu);
	/* Wait for any background-thread dispatch to finish before tearing down workers. */
	while (g_worker_pool.active_dispatch > 0 || g_worker_pool.remaining > 0) {
		pthread_cond_wait(&g_worker_pool.cv_done, &g_worker_pool.mu);
	}
	g_worker_pool.shutdown = 1;
	int n = g_worker_pool.nthreads;
	for (int i = 0; i < n; i++) joined[i] = g_worker_pool.threads[i];
	g_worker_pool.nthreads = 0;
	pthread_cond_broadcast(&g_worker_pool.cv_go);
	pthread_mutex_unlock(&g_worker_pool.mu);
	for (int i = 0; i < n; i++) pthread_join(joined[i], NULL);
	pthread_mutex_lock(&g_worker_pool.mu);
	g_worker_pool.shutdown = 0;
	pthread_mutex_unlock(&g_worker_pool.mu);
}
#else
typedef struct {
	SRWLOCK mu;
	CONDITION_VARIABLE cv_go;
	CONDITION_VARIABLE cv_done;
	HANDLE threads[WORKER_POOL_MAX];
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
	.mu = SRWLOCK_INIT,
	.cv_go = CONDITION_VARIABLE_INIT,
	.cv_done = CONDITION_VARIABLE_INIT,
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

static DWORD WINAPI worker_pool_main(LPVOID arg) {
	size_t id = (size_t)(uintptr_t)arg;
	unsigned long long seen = 0;
	AcquireSRWLockExclusive(&g_worker_pool.mu);
	for (;;) {
		while (g_worker_pool.gen == seen && !g_worker_pool.shutdown) {
			SleepConditionVariableSRW(&g_worker_pool.cv_go, &g_worker_pool.mu, INFINITE, 0);
		}
		if (g_worker_pool.gen != seen) {
			seen = g_worker_pool.gen;
			if ((int)id <= g_worker_pool.active_workers) {
				WorkerTaskFn fn = g_worker_pool.fn;
				void *ctx = g_worker_pool.ctx;
				ReleaseSRWLockExclusive(&g_worker_pool.mu);
				fn(ctx, id);
				AcquireSRWLockExclusive(&g_worker_pool.mu);
				if (--g_worker_pool.remaining == 0) {
					WakeAllConditionVariable(&g_worker_pool.cv_done);
				}
			}
		} else if (g_worker_pool.shutdown) {
			break;
		}
	}
	ReleaseSRWLockExclusive(&g_worker_pool.mu);
	return 0;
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
	AcquireSRWLockExclusive(&g_worker_pool.mu);
	if (g_worker_pool.shutdown) {
		ReleaseSRWLockExclusive(&g_worker_pool.mu);
		atomic_store(&g_worker_pool.busy, 0);
		for (int i = 0; i < count; i++) fn(ctx, (size_t)i);
		return;
	}
	while (g_worker_pool.nthreads < bg) {
		int id = g_worker_pool.nthreads + 1;
		HANDLE t = CreateThread(NULL, 1024 * 1024, worker_pool_main, (LPVOID)(uintptr_t)id, 0, NULL);
		if (!t) break;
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
		WakeAllConditionVariable(&g_worker_pool.cv_go);
	}
	ReleaseSRWLockExclusive(&g_worker_pool.mu);

	fn(ctx, 0);
	for (int i = run_bg + 1; i < count; i++) fn(ctx, (size_t)i);

	AcquireSRWLockExclusive(&g_worker_pool.mu);
	while (g_worker_pool.remaining > 0) {
		SleepConditionVariableSRW(&g_worker_pool.cv_done, &g_worker_pool.mu, INFINITE, 0);
	}
	g_worker_pool.active_workers = 0;
	g_worker_pool.active_dispatch = 0;
	WakeAllConditionVariable(&g_worker_pool.cv_done);
	ReleaseSRWLockExclusive(&g_worker_pool.mu);
	atomic_store(&g_worker_pool.busy, 0);
}

void worker_pool_shutdown(void) {
	HANDLE joined[WORKER_POOL_MAX];
	AcquireSRWLockExclusive(&g_worker_pool.mu);
	while (g_worker_pool.active_dispatch > 0 || g_worker_pool.remaining > 0) {
		SleepConditionVariableSRW(&g_worker_pool.cv_done, &g_worker_pool.mu, INFINITE, 0);
	}
	g_worker_pool.shutdown = 1;
	int n = g_worker_pool.nthreads;
	for (int i = 0; i < n; i++) joined[i] = g_worker_pool.threads[i];
	g_worker_pool.nthreads = 0;
	WakeAllConditionVariable(&g_worker_pool.cv_go);
	ReleaseSRWLockExclusive(&g_worker_pool.mu);
	for (int i = 0; i < n; i++) {
		WaitForSingleObject(joined[i], INFINITE);
		CloseHandle(joined[i]);
	}
	AcquireSRWLockExclusive(&g_worker_pool.mu);
	g_worker_pool.shutdown = 0;
	ReleaseSRWLockExclusive(&g_worker_pool.mu);
}
#endif
#endif

#endif
