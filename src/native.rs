#[repr(C)]
#[derive(Debug, Default, Clone, Copy)]
pub struct NativeGpuStats {
    pub gpu_util_pct: f64,
    pub renderer_pct: f64,
    pub tiler_pct: f64,
    pub gpu_mem_mb: f64,
}

#[repr(C)]
#[derive(Debug, Default, Clone, Copy)]
pub struct NativeProcStats {
    pub wine_cpu_ns: f64,
    pub wine_rss_mb: f64,
    pub steam_rss_mb: f64,
    pub wine_proc_count: u32,
}

#[repr(C)]
#[derive(Debug, Default, Clone, Copy)]
pub struct NativePowerState {
    pub thermal_state: i32,
    pub low_power_mode: i32,
}

impl NativePowerState {
    pub fn thermal_label(&self) -> &'static str {
        match self.thermal_state {
            0 => "Nominal",
            1 => "Fair",
            2 => "Serious (throttling risk)",
            3 => "Critical (thermal throttle)",
            _ => "Unknown",
        }
    }
}

extern "C" {
    fn m4_native_read_gpu(out: *mut NativeGpuStats) -> i32;
    fn m4_native_read_wine_procs(out: *mut NativeProcStats) -> i32;
    fn m4_native_read_power_state(out: *mut NativePowerState) -> i32;
    fn m4_native_has_wineserver() -> i32;
}

pub fn read_gpu_stats() -> Option<NativeGpuStats> {
    let mut s = NativeGpuStats::default();
    let rc = unsafe { m4_native_read_gpu(&mut s) };
    if rc == 0 {
        Some(s)
    } else {
        None
    }
}

pub fn read_wine_proc_stats() -> Option<NativeProcStats> {
    let mut s = NativeProcStats::default();
    let rc = unsafe { m4_native_read_wine_procs(&mut s) };
    if rc == 0 {
        Some(s)
    } else {
        None
    }
}

pub fn read_power_state() -> NativePowerState {
    let mut s = NativePowerState::default();
    unsafe {
        m4_native_read_power_state(&mut s);
    }
    s
}

pub fn has_wineserver_running() -> bool {
    unsafe { m4_native_has_wineserver() != 0 }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn native_iokit_reads_gpu_and_power_without_fork() {
        let gpu = read_gpu_stats().expect("IOAccelerator should be readable on macOS");
        assert!((0.0..=100.0).contains(&gpu.gpu_util_pct));
        assert!(gpu.gpu_mem_mb >= 0.0);

        let pwr = read_power_state();
        assert!((0..=3).contains(&pwr.thermal_state));
        assert!(pwr.low_power_mode == 0 || pwr.low_power_mode == 1);
    }

    #[test]
    fn native_libproc_scans_cleanly() {
        let procs = read_wine_proc_stats().expect("libproc scan should succeed");
        assert!(procs.wine_rss_mb >= 0.0);
        assert!(procs.steam_rss_mb >= 0.0);
    }
}
