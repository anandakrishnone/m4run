#import <Foundation/Foundation.h>
#import <QuartzCore/CAMetalLayer.h>
#import <objc/runtime.h>
#include <fcntl.h>
#include <mach/mach_time.h>
#include <os/lock.h>
#include <pthread.h>
#include <pthread/qos.h>
#include <sched.h>
#include <stdatomic.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/mman.h>
#include <sys/resource.h>
#include <time.h>
#include <unistd.h>

// Loop 06 Optimized Render-Thread Interposer:
// - Zero-lock-per-frame TLS ring batching + lock-free mmap shared-memory ring ("SMFR")
// - Cached CAMetalLayer pointer (eliminates per-frame ObjC property checks)
// - Apple Silicon ARM64 `yield` spin tail after mach_wait_until() (eliminates sched_yield Mach trap)
// - P-core QOS_CLASS_USER_INTERACTIVE pin

#define RING_BATCH 128
#define MAX_THREADS 16
#define SHM_MAGIC 0x534D4652U
#define SHM_VERSION 1U
#define SHM_RING_SIZE 256U

typedef struct {
    uint32_t magic;
    uint32_t version;
    uint16_t width;
    uint16_t height;
    uint32_t reserved;
    _Atomic uint64_t write_seq;
    uint64_t pad;
    uint32_t dt_us_ring[SHM_RING_SIZE];
} m4_shm_ring_t;

typedef struct {
    uint64_t frame_idx;
    uint64_t elapsed_us;
    uint64_t dt_us;
    uint16_t width;
    uint16_t height;
} m4_frame_rec_t;

typedef struct {
    m4_frame_rec_t recs[RING_BATCH];
    int len;
    uint64_t start_ns;
    uint64_t last_ns;
    uint64_t frame_count;
} m4_tls_batch_t;

static os_unfair_lock g_io_lock = OS_UNFAIR_LOCK_INIT;
static FILE *g_fp = NULL;
static char *g_io_buf = NULL;
static m4_shm_ring_t *g_shm = NULL;
static int g_shm_fd = -1;
static m4_tls_batch_t *g_registered[MAX_THREADS];
static int g_registered_count = 0;

static IMP g_orig_nextDrawable = NULL;
static int g_force_no_displaysync = 0;
static int g_triple_buffer = 0;
static int g_pcore_boost = 1;
static uint64_t g_target_interval_abs = 0;
static uint64_t g_spin_margin_abs = 0;
static mach_timebase_info_data_t g_tb = {1, 1};

static __thread int t_qos_boosted = 0;
static __thread uint64_t t_last_pace_abs = 0;
static __thread void *t_configured_layer = NULL;
static __thread m4_tls_batch_t *t_batch = NULL;

static inline uint64_t ns_to_abs(uint64_t ns) {
    if (__builtin_expect(g_tb.numer == g_tb.denom, 1)) return ns;
    return (uint64_t)((__uint128_t)ns * g_tb.denom / g_tb.numer);
}

static inline void cpu_relax_spin(void) {
#if defined(__aarch64__)
    __asm__ volatile("yield" ::: "memory");
#else
    sched_yield();
#endif
}

static void open_shm_if_configured(void) {
    const char *shm_path = getenv("M4BENCH_SHM_PATH");
    if (!shm_path || shm_path[0] == '\0') return;
    int fd = open(shm_path, O_RDWR | O_CREAT, 0600);
    if (fd < 0) return;
    if (ftruncate(fd, (off_t)sizeof(m4_shm_ring_t)) != 0) {
        close(fd);
        return;
    }
    void *mem = mmap(NULL, sizeof(m4_shm_ring_t), PROT_READ | PROT_WRITE, MAP_SHARED, fd, 0);
    if (mem == MAP_FAILED) {
        close(fd);
        return;
    }
    m4_shm_ring_t *ring = (m4_shm_ring_t *)mem;
    memset(ring, 0, sizeof(*ring));
    ring->magic = SHM_MAGIC;
    ring->version = SHM_VERSION;
    atomic_store_explicit(&ring->write_seq, 0ULL, memory_order_release);
    g_shm_fd = fd;
    g_shm = ring;
}

static void open_csv_locked(void) {
    if (g_fp) return;
    const char *out = getenv("M4BENCH_FRAMES_CSV");
    if (out && out[0] != '\0') {
        g_fp = fopen(out, "w");
        if (g_fp) {
            g_io_buf = (char *)malloc(65536);
            if (g_io_buf) {
                setvbuf(g_fp, g_io_buf, _IOFBF, 65536);
            }
            fprintf(g_fp, "frame,elapsed_s,frametime_ms,width,height\n");
        }
    }
}

static void flush_tls_locked(m4_tls_batch_t *b) {
    if (!b || b->len <= 0) return;
    open_csv_locked();
    if (!g_fp) {
        b->len = 0;
        return;
    }
    // Pure integer formatting (zero floating-point dtoa on the render thread)
    for (int i = 0; i < b->len; i++) {
        const m4_frame_rec_t *r = &b->recs[i];
        unsigned long long el_s = (unsigned long long)(r->elapsed_us / 1000000ULL);
        unsigned long long el_frac = (unsigned long long)((r->elapsed_us % 1000000ULL) / 100ULL);
        unsigned long long dt_ms = (unsigned long long)(r->dt_us / 1000ULL);
        unsigned long long dt_frac = (unsigned long long)(r->dt_us % 1000ULL);
        fprintf(g_fp, "%llu,%llu.%04llu,%llu.%03llu,%u,%u\n",
                (unsigned long long)r->frame_idx,
                el_s, el_frac,
                dt_ms, dt_frac,
                (unsigned)r->width, (unsigned)r->height);
    }
    fflush(g_fp);
    b->len = 0;
}

static m4_tls_batch_t *get_tls_batch(void) {
    if (t_batch) return t_batch;
    m4_tls_batch_t *b = (m4_tls_batch_t *)calloc(1, sizeof(m4_tls_batch_t));
    if (!b) return NULL;
    os_unfair_lock_lock(&g_io_lock);
    if (g_registered_count < MAX_THREADS) {
        g_registered[g_registered_count++] = b;
    }
    os_unfair_lock_unlock(&g_io_lock);
    t_batch = b;
    return b;
}

/// Precision Apple Silicon hybrid frame pacer using Mach kernel mach_wait_until()
/// (~50 us wake accuracy) + lock-free ARM64 `yield` 180 us spin tail (zero sched_yield Mach trap).
static inline void pace_frame_mach(void) {
    uint64_t now = mach_absolute_time();
    if (t_last_pace_abs == 0) {
        t_last_pace_abs = now;
        return;
    }
    uint64_t deadline = t_last_pace_abs + g_target_interval_abs;
    if (now < deadline) {
        if (deadline - now > g_spin_margin_abs) {
            mach_wait_until(deadline - g_spin_margin_abs);
        }
        while (mach_absolute_time() < deadline) {
            cpu_relax_spin();
        }
        t_last_pace_abs = deadline;
    } else {
        // Frame ran long (e.g. shader hitch): reset phase to prevent burst catch-up frames
        t_last_pace_abs = now;
    }
}

static id swizzled_nextDrawable(id self, SEL _cmd) {
    if (__builtin_expect(g_pcore_boost && !t_qos_boosted, 0)) {
        pthread_set_qos_class_self_np(QOS_CLASS_USER_INTERACTIVE, 0);
        t_qos_boosted = 1;
    }

    CAMetalLayer *layer = (CAMetalLayer *)self;
    if (__builtin_expect(t_configured_layer != (__bridge void *)layer, 0)) {
        if (g_force_no_displaysync && layer.displaySyncEnabled) {
            layer.displaySyncEnabled = NO;
            layer.allowsNextDrawableTimeout = NO;
        }
        if (g_triple_buffer && layer.maximumDrawableCount < 3) {
            layer.maximumDrawableCount = 3;
        }
        t_configured_layer = (__bridge void *)layer;
    }

    if (g_target_interval_abs > 0) {
        pace_frame_mach();
    }

    id drawable = ((id (*)(id, SEL))g_orig_nextDrawable)(self, _cmd);
    if (__builtin_expect(!drawable, 0)) return nil;

    CGSize sz = layer.drawableSize;
    int w = (int)sz.width;
    int h = (int)sz.height;
    if (__builtin_expect(w < 320 || h < 200, 0)) return drawable;

    // Zero locks on 127 of 128 frames!
    m4_tls_batch_t *b = get_tls_batch();
    if (!b) return drawable;

    uint64_t now = clock_gettime_nsec_np(CLOCK_UPTIME_RAW);
    if (__builtin_expect(b->start_ns == 0, 0)) {
        b->start_ns = now;
        b->last_ns = now;
        return drawable;
    }

    uint64_t dt_us = (now - b->last_ns) / 1000ULL;
    uint64_t elapsed_us = (now - b->start_ns) / 1000ULL;
    b->last_ns = now;
    b->frame_count++;

    // Publish directly to lock-free mmap shared memory ring for zero-I/O live Swift HUD
    if (g_shm) {
        uint64_t seq = atomic_load_explicit(&g_shm->write_seq, memory_order_relaxed);
        g_shm->width = (uint16_t)(w > 65535 ? 65535 : w);
        g_shm->height = (uint16_t)(h > 65535 ? 65535 : h);
        g_shm->dt_us_ring[seq & (SHM_RING_SIZE - 1U)] = (uint32_t)(dt_us > 0xFFFFFFFFULL ? 0xFFFFFFFFU : dt_us);
        atomic_store_explicit(&g_shm->write_seq, seq + 1ULL, memory_order_release);
    }

    m4_frame_rec_t *rec = &b->recs[b->len++];
    rec->frame_idx = b->frame_count;
    rec->elapsed_us = elapsed_us;
    rec->dt_us = dt_us;
    rec->width = (uint16_t)(w > 65535 ? 65535 : w);
    rec->height = (uint16_t)(h > 65535 ? 65535 : h);

    if (__builtin_expect(b->len >= RING_BATCH, 0)) {
        os_unfair_lock_lock(&g_io_lock);
        flush_tls_locked(b);
        os_unfair_lock_unlock(&g_io_lock);
    }
    return drawable;
}

__attribute__((destructor))
static void m4bench_fini(void) {
    os_unfair_lock_lock(&g_io_lock);
    for (int i = 0; i < g_registered_count; i++) {
        flush_tls_locked(g_registered[i]);
    }
    if (g_fp) {
        fclose(g_fp);
        g_fp = NULL;
    }
    if (g_io_buf) {
        free(g_io_buf);
        g_io_buf = NULL;
    }
    if (g_shm) {
        munmap(g_shm, sizeof(m4_shm_ring_t));
        g_shm = NULL;
    }
    if (g_shm_fd >= 0) {
        close(g_shm_fd);
        g_shm_fd = -1;
    }
    os_unfair_lock_unlock(&g_io_lock);
}

__attribute__((constructor))
static void m4bench_init(void) {
    mach_timebase_info(&g_tb);
    open_shm_if_configured();

    const char *no_sync = getenv("M4BENCH_NO_DISPLAYSYNC");
    if (no_sync && no_sync[0] == '1') {
        g_force_no_displaysync = 1;
    }
    const char *tb = getenv("M4BENCH_TRIPLE_BUFFER");
    if (tb && tb[0] == '1') {
        g_triple_buffer = 1;
    }
    const char *pcore = getenv("M4BENCH_PCORE_BOOST");
    if (pcore && pcore[0] == '0') {
        g_pcore_boost = 0;
    }
    const char *fps_env = getenv("M4BENCH_TARGET_FPS");
    if (fps_env && fps_env[0] != '\0') {
        long fps = strtol(fps_env, NULL, 10);
        if (fps >= 24 && fps <= 240) {
            uint64_t interval_ns = 1000000000ULL / (uint64_t)fps;
            g_target_interval_abs = ns_to_abs(interval_ns);
            g_spin_margin_abs = ns_to_abs(180000ULL); // 180 us ARM64 yield tail after mach_wait_until
            g_force_no_displaysync = 1;
        }
    }

    if (g_pcore_boost) {
        pthread_set_qos_class_self_np(QOS_CLASS_USER_INTERACTIVE, 0);
        (void)setpriority(PRIO_PROCESS, 0, -4);
    }

    const char *out = getenv("M4BENCH_FRAMES_CSV");
    if ((!out || out[0] == '\0') && !g_shm && !g_force_no_displaysync && !g_triple_buffer &&
        g_target_interval_abs == 0 && !g_pcore_boost) {
        return;
    }

    Class cls = objc_getClass("CAMetalLayer");
    if (!cls) return;
    Method m = class_getInstanceMethod(cls, @selector(nextDrawable));
    if (!m) return;
    g_orig_nextDrawable = method_setImplementation(m, (IMP)swizzled_nextDrawable);
}
