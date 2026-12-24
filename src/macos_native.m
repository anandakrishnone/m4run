#import <Foundation/Foundation.h>
#import <IOKit/IOKitLib.h>
#include <libproc.h>
#include <mach/mach_time.h>
#include <stdint.h>
#include <stdlib.h>
#include <string.h>
#include <strings.h>

typedef struct {
    double gpu_util_pct;
    double renderer_pct;
    double tiler_pct;
    double gpu_mem_mb;
} m4_gpu_stats_t;

typedef struct {
    double wine_cpu_ns;
    double wine_rss_mb;
    double steam_rss_mb;
    uint32_t wine_proc_count;
} m4_proc_stats_t;

typedef struct {
    int32_t thermal_state;   // 0=Nominal, 1=Fair, 2=Serious, 3=Critical
    int32_t low_power_mode;  // 0=Off, 1=On
} m4_power_state_t;

static double cf_dict_double(CFDictionaryRef dict, CFStringRef key) {
    if (!dict) return 0.0;
    CFTypeRef val = CFDictionaryGetValue(dict, key);
    if (!val || CFGetTypeID(val) != CFNumberGetTypeID()) return 0.0;
    double out = 0.0;
    if (CFNumberGetValue((CFNumberRef)val, kCFNumberDoubleType, &out)) {
        return out;
    }
    int64_t iv = 0;
    if (CFNumberGetValue((CFNumberRef)val, kCFNumberSInt64Type, &iv)) {
        return (double)iv;
    }
    return 0.0;
}

/// Zero-fork in-process IOKit query of Apple Silicon IOAccelerator PerformanceStatistics.
/// Runs in ~0.1 ms vs ~30 ms spawning `ioreg`.
int32_t m4_native_read_gpu(m4_gpu_stats_t *out) {
    if (!out) return -1;
    memset(out, 0, sizeof(*out));

    CFMutableDictionaryRef matching = IOServiceMatching("IOAccelerator");
    if (!matching) return -1;

    io_iterator_t iter = IO_OBJECT_NULL;
    kern_return_t kr = IOServiceGetMatchingServices(kIOMainPortDefault, matching, &iter);
    if (kr != KERN_SUCCESS) return -1;

    int found = 0;
    io_object_t service = IO_OBJECT_NULL;
    while ((service = IOIteratorNext(iter)) != IO_OBJECT_NULL) {
        CFTypeRef perf = IORegistryEntryCreateCFProperty(
            service, CFSTR("PerformanceStatistics"), kCFAllocatorDefault, 0);
        if (perf && CFGetTypeID(perf) == CFDictionaryGetTypeID()) {
            CFDictionaryRef d = (CFDictionaryRef)perf;
            double dev = cf_dict_double(d, CFSTR("Device Utilization %"));
            double ren = cf_dict_double(d, CFSTR("Renderer Utilization %"));
            double til = cf_dict_double(d, CFSTR("Tiler Utilization %"));
            double mem_b = cf_dict_double(d, CFSTR("In use system memory"));
            if (dev > out->gpu_util_pct || !found) {
                out->gpu_util_pct = dev;
                out->renderer_pct = ren;
                out->tiler_pct = til;
                out->gpu_mem_mb = mem_b / (1024.0 * 1024.0);
                found = 1;
            }
        }
        if (perf) CFRelease(perf);
        IOObjectRelease(service);
    }
    IOObjectRelease(iter);
    return found ? 0 : -1;
}

static int ci_contains(const char *hay, const char *needle) {
    return strcasestr(hay, needle) != NULL;
}

/// Zero-fork in-process libproc scan of Wine/Steam RSS and cumulative CPU time (nanoseconds).
int32_t m4_native_read_wine_procs(m4_proc_stats_t *out) {
    if (!out) return -1;
    memset(out, 0, sizeof(*out));

    int num_bytes = proc_listallpids(NULL, 0);
    if (num_bytes <= 0) return -1;

    int cap = num_bytes + 64;
    pid_t *pids = (pid_t *)malloc((size_t)cap * sizeof(pid_t));
    if (!pids) return -1;

    int count = proc_listallpids(pids, cap * (int)sizeof(pid_t));
    if (count <= 0) {
        free(pids);
        return -1;
    }

    mach_timebase_info_data_t tb = {1, 1};
    mach_timebase_info(&tb);

    char pathbuf[PROC_PIDPATHINFO_MAXSIZE];
    struct proc_taskinfo ti;

    for (int i = 0; i < count; i++) {
        pid_t pid = pids[i];
        if (pid <= 1) continue;

        int plen = proc_pidpath(pid, pathbuf, sizeof(pathbuf));
        if (plen <= 0) continue;
        pathbuf[sizeof(pathbuf) - 1] = '\0';

        // Quick substring filter before fetching taskinfo
        if (!ci_contains(pathbuf, "wine") &&
            !ci_contains(pathbuf, ".exe") &&
            !ci_contains(pathbuf, "ittakestwo") &&
            !ci_contains(pathbuf, "deathsdoor") &&
            !ci_contains(pathbuf, "steamwebhelper")) {
            continue;
        }

        // Exclude our own CLI binary if path happens to match
        const char *base = strrchr(pathbuf, '/');
        base = base ? (base + 1) : pathbuf;
        if (strcasecmp(base, "m4run") == 0) continue;

        int sz = proc_pidinfo(pid, PROC_PIDTASKINFO, 0, &ti, (int)sizeof(ti));
        if (sz != (int)sizeof(ti)) continue;

        double rss_mb = (double)ti.pti_resident_size / (1024.0 * 1024.0);
        if (ci_contains(pathbuf, "steamwebhelper") || ci_contains(base, "steam.exe")) {
            out->steam_rss_mb += rss_mb;
        } else {
            uint64_t ticks = ti.pti_total_user + ti.pti_total_system;
            double cpu_ns = (double)ticks * (double)tb.numer / (double)tb.denom;
            out->wine_cpu_ns += cpu_ns;
            out->wine_rss_mb += rss_mb;
            out->wine_proc_count++;
        }
    }

    free(pids);
    return 0;
}

/// Zero-fork native check of macOS thermal throttling state and Low Power Mode.
int32_t m4_native_read_power_state(m4_power_state_t *out) {
    if (!out) return -1;
    @autoreleasepool {
        NSProcessInfo *info = [NSProcessInfo processInfo];
        out->thermal_state = (int32_t)info.thermalState;
        out->low_power_mode = info.isLowPowerModeEnabled ? 1 : 0;
    }
    return 0;
}

/// Zero-fork fast check whether any `wineserver` process is currently running.
int32_t m4_native_has_wineserver(void) {
    int num_bytes = proc_listallpids(NULL, 0);
    if (num_bytes <= 0) return 0;
    int cap = num_bytes + 64;
    pid_t *pids = (pid_t *)malloc((size_t)cap * sizeof(pid_t));
    if (!pids) return 0;
    int count = proc_listallpids(pids, cap * (int)sizeof(pid_t));
    char namebuf[256];
    int found = 0;
    for (int i = 0; i < count; i++) {
        if (pids[i] <= 1) continue;
        if (proc_name(pids[i], namebuf, sizeof(namebuf)) > 0) {
            if (strcmp(namebuf, "wineserver") == 0) {
                found = 1;
                break;
            }
        }
    }
    free(pids);
    return found;
}
