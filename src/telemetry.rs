use std::fs;
use std::path::{Path, PathBuf};
use std::sync::{Arc, Condvar, Mutex};
use std::thread;
use std::time::{Duration, Instant, SystemTime, UNIX_EPOCH};

use crate::native::{read_gpu_stats, read_wine_proc_stats};

#[derive(Debug, Clone)]
pub struct TelemetrySample {
    pub elapsed_s: f64,
    pub gpu_util_pct: f64,
    pub renderer_pct: f64,
    pub tiler_pct: f64,
    pub gpu_mem_mb: f64,
    pub wine_cpu_pct: f64,
    pub wine_rss_mb: f64,
    pub steam_rss_mb: f64,
}

#[derive(Debug, Clone)]
pub struct FrameSample {
    pub _elapsed_s: f64,
    pub frametime_ms: f64,
}

#[derive(Debug, Clone)]
pub struct BenchmarkSummary {
    pub appid: String,
    pub game_name: String,
    pub mode: String,
    pub timestamp: u64,
    pub duration_s: f64,
    pub hud_samples: usize,
    pub render_res: String,
    pub avg_fps: f64,
    pub low_1pct_fps: f64,
    pub low_01pct_fps: f64,
    pub avg_ft_ms: f64,
    pub p50_ft_ms: f64,
    pub p95_ft_ms: f64,
    pub p99_ft_ms: f64,
    pub stutter_frames: usize,
    pub avg_gpu_pct: f64,
    pub peak_gpu_pct: f64,
    pub avg_gpu_mem_mb: f64,
    pub avg_wine_cpu_pct: f64,
    pub peak_wine_rss_mb: f64,
    pub avg_steam_rss_mb: f64,
    pub notes: String,
}

pub fn check_preflight_gpu() -> (f64, f64) {
    let s = collect_gpu_only(0.0);
    (s.gpu_util_pct, s.gpu_mem_mb)
}

pub struct TelemetrySession {
    stop_signal: Arc<(Mutex<bool>, Condvar)>,
    samples: Arc<Mutex<Vec<TelemetrySample>>>,
    handle: Option<thread::JoinHandle<()>>,
    started: Instant,
}

impl TelemetrySession {
    /// Start low-overhead system telemetry (1.5s Condvar-paced IOAccelerator + process sampling).
    /// Frame timing is captured in-process at nanosecond precision by libm4bench.dylib (zero logd tap).
    pub fn start(appid: &str, mode: &str) -> Self {
        let stop_signal = Arc::new((Mutex::new(false), Condvar::new()));
        let samples = Arc::new(Mutex::new(Vec::with_capacity(256)));
        let started = Instant::now();

        let stop_c = Arc::clone(&stop_signal);
        let samples_c = Arc::clone(&samples);
        let t0 = started;
        let handle = thread::spawn(move || {
            let interval = Duration::from_millis(1500);
            let mut prev_cpu_ns: Option<f64> = None;
            let mut prev_wall = Instant::now();
            loop {
                let s = collect_system_sample(
                    t0.elapsed().as_secs_f64(),
                    &mut prev_cpu_ns,
                    &mut prev_wall,
                );
                if let Ok(mut guard) = samples_c.lock() {
                    guard.push(s);
                }
                let (lock, cvar) = &*stop_c;
                if let Ok(guard) = lock.lock() {
                    if *guard {
                        break;
                    }
                    let res = cvar.wait_timeout(guard, interval);
                    if let Ok((g, _)) = res {
                        if *g {
                            break;
                        }
                    }
                }
            }
        });

        println!(
            "[telemetry] Low-overhead M4 profiler started for AppID {} (mode={})",
            appid, mode
        );

        Self {
            stop_signal,
            samples,
            handle: Some(handle),
            started,
        }
    }

    pub fn stop_and_save(
        mut self,
        bench_dir: &Path,
        appid: &str,
        game_name: &str,
        mode: &str,
        notes: &str,
        frames_csv: Option<&Path>,
    ) -> Result<(BenchmarkSummary, PathBuf), String> {
        {
            let (lock, cvar) = &*self.stop_signal;
            if let Ok(mut stopped) = lock.lock() {
                *stopped = true;
                cvar.notify_all();
            }
        }
        if let Some(h) = self.handle.take() {
            let _ = h.join();
        }

        let dur = self.started.elapsed().as_secs_f64();
        let sys_samples = self.samples.lock().map(|g| g.clone()).unwrap_or_default();
        let mut frames = Vec::new();
        let mut render_res = String::new();

        if let Some(fcsv) = frames_csv {
            if let Ok((parsed_frames, res_str)) = parse_m4bench_csv(fcsv) {
                frames = parsed_frames;
                render_res = res_str;
            }
        }

        let summary = compute_summary(
            appid,
            game_name,
            mode,
            dur,
            &sys_samples,
            &frames,
            &render_res,
            notes,
        );
        fs::create_dir_all(bench_dir).map_err(|e| e.to_string())?;
        let ts = summary.timestamp;
        let out_json = bench_dir.join(format!("{}-{}-{}.json", appid, mode, ts));
        let out_csv = bench_dir.join(format!("{}-{}-{}.csv", appid, mode, ts));

        fs::write(&out_json, summary_to_json(&summary)).map_err(|e| e.to_string())?;

        let mut csv = String::with_capacity(sys_samples.len() * 64 + 96);
        csv.push_str(
            "elapsed_s,gpu_util_pct,renderer_pct,tiler_pct,gpu_mem_mb,wine_cpu_pct,wine_rss_mb,steam_rss_mb\n",
        );
        for s in &sys_samples {
            csv.push_str(&format!(
                "{:.2},{:.1},{:.1},{:.1},{:.1},{:.1},{:.1},{:.1}\n",
                s.elapsed_s,
                s.gpu_util_pct,
                s.renderer_pct,
                s.tiler_pct,
                s.gpu_mem_mb,
                s.wine_cpu_pct,
                s.wine_rss_mb,
                s.steam_rss_mb
            ));
        }
        let _ = fs::write(&out_csv, csv);

        Ok((summary, out_json))
    }
}

fn collect_gpu_only(elapsed_s: f64) -> TelemetrySample {
    let g = read_gpu_stats().unwrap_or_default();
    TelemetrySample {
        elapsed_s,
        gpu_util_pct: g.gpu_util_pct,
        renderer_pct: g.renderer_pct,
        tiler_pct: g.tiler_pct,
        gpu_mem_mb: g.gpu_mem_mb,
        wine_cpu_pct: 0.0,
        wine_rss_mb: 0.0,
        steam_rss_mb: 0.0,
    }
}

fn collect_system_sample(
    elapsed_s: f64,
    prev_cpu_ns: &mut Option<f64>,
    prev_wall: &mut Instant,
) -> TelemetrySample {
    let mut sample = collect_gpu_only(elapsed_s);
    if let Some(p) = read_wine_proc_stats() {
        let now = Instant::now();
        let wall_ns = now.duration_since(*prev_wall).as_nanos() as f64;
        if let Some(prev) = *prev_cpu_ns {
            if wall_ns > 1_000_000.0 && p.wine_cpu_ns >= prev {
                sample.wine_cpu_pct = ((p.wine_cpu_ns - prev) / wall_ns) * 100.0;
            }
        }
        *prev_cpu_ns = Some(p.wine_cpu_ns);
        *prev_wall = now;
        sample.wine_rss_mb = p.wine_rss_mb;
        sample.steam_rss_mb = p.steam_rss_mb;
    }
    sample
}

pub fn parse_m4bench_csv(path: &Path) -> Result<(Vec<FrameSample>, String), String> {
    let txt = fs::read_to_string(path).map_err(|e| e.to_string())?;
    Ok(parse_m4bench_csv_str(&txt))
}

pub fn parse_m4bench_csv_str(txt: &str) -> (Vec<FrameSample>, String) {
    let mut frames = Vec::new();
    let mut last_res = String::new();
    for line in txt.lines().skip(1) {
        let mut it = line.split(',');
        let _frame = it.next();
        let elapsed_s: f64 = it.next().and_then(|s| s.parse().ok()).unwrap_or(0.0);
        let ft_ms: f64 = it.next().and_then(|s| s.parse().ok()).unwrap_or(0.0);
        let w = it.next().map(str::trim).unwrap_or("");
        let h = it.next().map(str::trim).unwrap_or("");
        if !w.is_empty() && !h.is_empty() {
            last_res = format!("{}x{}", w, h);
        }
        // Keep real rendered frames (filter multi-second loading screen pauses > 500 ms and bogus < 0.2 ms)
        if (0.2..=500.0).contains(&ft_ms) {
            frames.push(FrameSample {
                _elapsed_s: elapsed_s,
                frametime_ms: ft_ms,
            });
        }
    }
    (frames, last_res)
}

pub fn percentile(sorted: &[f64], p: f64) -> f64 {
    if sorted.is_empty() {
        return 0.0;
    }
    let idx = ((sorted.len() as f64 - 1.0) * p).round() as usize;
    sorted[idx.min(sorted.len() - 1)]
}

pub fn compute_summary(
    appid: &str,
    game_name: &str,
    mode: &str,
    duration_s: f64,
    sys: &[TelemetrySample],
    frames: &[FrameSample],
    render_res: &str,
    notes: &str,
) -> BenchmarkSummary {
    let ts = SystemTime::now()
        .duration_since(UNIX_EPOCH)
        .map(|d| d.as_secs())
        .unwrap_or(0);

    // Trim first 5% of frames (splash/startup) when sample count > 100
    let slice = if frames.len() > 100 {
        &frames[frames.len() / 20..]
    } else {
        frames
    };

    let mut ft_list: Vec<f64> = slice.iter().map(|h| h.frametime_ms).collect();
    ft_list.sort_by(|a, b| a.partial_cmp(b).unwrap_or(std::cmp::Ordering::Equal));

    let avg_ft_ms = if ft_list.is_empty() {
        0.0
    } else {
        ft_list.iter().sum::<f64>() / ft_list.len() as f64
    };
    let avg_fps = if avg_ft_ms > 0.01 {
        1000.0 / avg_ft_ms
    } else {
        0.0
    };
    let p50_ft_ms = percentile(&ft_list, 0.50);
    let p95_ft_ms = percentile(&ft_list, 0.95);
    let p99_ft_ms = percentile(&ft_list, 0.99);
    let p999_ft_ms = percentile(&ft_list, 0.999);
    let low_1pct_fps = if p99_ft_ms > 0.01 {
        1000.0 / p99_ft_ms
    } else {
        0.0
    };
    let low_01pct_fps = if p999_ft_ms > 0.01 {
        1000.0 / p999_ft_ms
    } else {
        0.0
    };
    let stutter_frames = ft_list.iter().filter(|&&ms| ms > 25.0).count();

    let n = sys.len().max(1) as f64;
    let avg_gpu_pct = sys.iter().map(|s| s.gpu_util_pct).sum::<f64>() / n;
    let peak_gpu_pct = sys
        .iter()
        .map(|s| s.gpu_util_pct)
        .fold(0.0_f64, f64::max);
    let avg_gpu_mem_mb = sys.iter().map(|s| s.gpu_mem_mb).sum::<f64>() / n;
    let avg_wine_cpu_pct = sys.iter().map(|s| s.wine_cpu_pct).sum::<f64>() / n;
    let peak_wine_rss_mb = sys
        .iter()
        .map(|s| s.wine_rss_mb)
        .fold(0.0_f64, f64::max);
    let avg_steam_rss_mb = sys.iter().map(|s| s.steam_rss_mb).sum::<f64>() / n;

    BenchmarkSummary {
        appid: appid.to_string(),
        game_name: game_name.to_string(),
        mode: mode.to_string(),
        timestamp: ts,
        duration_s,
        hud_samples: slice.len(),
        render_res: render_res.to_string(),
        avg_fps,
        low_1pct_fps,
        low_01pct_fps,
        avg_ft_ms,
        p50_ft_ms,
        p95_ft_ms,
        p99_ft_ms,
        stutter_frames,
        avg_gpu_pct,
        peak_gpu_pct,
        avg_gpu_mem_mb,
        avg_wine_cpu_pct,
        peak_wine_rss_mb,
        avg_steam_rss_mb,
        notes: notes.to_string(),
    }
}

fn escape_json(s: &str) -> String {
    s.replace('\\', "\\\\")
        .replace('"', "\\\"")
        .replace('\n', "\\n")
        .replace('\r', "")
}

pub fn summary_to_json(s: &BenchmarkSummary) -> String {
    format!(
        "{{\n  \"appid\": \"{}\",\n  \"game_name\": \"{}\",\n  \"mode\": \"{}\",\n  \"timestamp\": {},\n  \"duration_s\": {:.1},\n  \"hud_samples\": {},\n  \"render_res\": \"{}\",\n  \"avg_fps\": {:.2},\n  \"low_1pct_fps\": {:.2},\n  \"low_01pct_fps\": {:.2},\n  \"avg_ft_ms\": {:.2},\n  \"p50_ft_ms\": {:.2},\n  \"p95_ft_ms\": {:.2},\n  \"p99_ft_ms\": {:.2},\n  \"stutter_frames\": {},\n  \"avg_gpu_pct\": {:.1},\n  \"peak_gpu_pct\": {:.1},\n  \"avg_gpu_mem_mb\": {:.1},\n  \"avg_wine_cpu_pct\": {:.1},\n  \"peak_wine_rss_mb\": {:.1},\n  \"avg_steam_rss_mb\": {:.1},\n  \"notes\": \"{}\"\n}}\n",
        escape_json(&s.appid),
        escape_json(&s.game_name),
        escape_json(&s.mode),
        s.timestamp,
        s.duration_s,
        s.hud_samples,
        escape_json(&s.render_res),
        s.avg_fps,
        s.low_1pct_fps,
        s.low_01pct_fps,
        s.avg_ft_ms,
        s.p50_ft_ms,
        s.p95_ft_ms,
        s.p99_ft_ms,
        s.stutter_frames,
        s.avg_gpu_pct,
        s.peak_gpu_pct,
        s.avg_gpu_mem_mb,
        s.avg_wine_cpu_pct,
        s.peak_wine_rss_mb,
        s.avg_steam_rss_mb,
        escape_json(&s.notes)
    )
}

pub fn print_summary(s: &BenchmarkSummary) {
    println!("\n==================== m4run BENCHMARK SUMMARY ====================");
    println!(
        "Game:       {} (AppID {}) | Render Res: {}",
        s.game_name,
        s.appid,
        if s.render_res.is_empty() {
            "unknown"
        } else {
            &s.render_res
        }
    );
    println!(
        "Mode:       {} | Duration: {:.1}s | Frames Captured: {}",
        s.mode, s.duration_s, s.hud_samples
    );
    if s.hud_samples > 0 {
        let status = if s.avg_fps >= 115.0 && s.low_1pct_fps >= 60.0 {
            "ELITE (120+ FPS)"
        } else if s.avg_fps >= 58.0 && s.p95_ft_ms <= 20.0 {
            "PASS (60 FPS locked)"
        } else if s.avg_fps >= 50.0 {
            "NEAR (needs minor tuning)"
        } else {
            "BELOW TARGET (<50 FPS)"
        };
        println!(
            "FPS:        Avg {:.1} | 1% Low {:.1} | 0.1% Low {:.1}  --> {}",
            s.avg_fps, s.low_1pct_fps, s.low_01pct_fps, status
        );
        println!(
            "Frametime:  Avg {:.2}ms | p50 {:.2}ms | p95 {:.2}ms | p99 {:.2}ms | Stutters(>25ms): {}",
            s.avg_ft_ms, s.p50_ft_ms, s.p95_ft_ms, s.p99_ft_ms, s.stutter_frames
        );
    } else {
        println!("FPS:        No Metal present frames captured.");
    }
    println!(
        "M4 GPU:     Avg {:.1}% | Peak {:.1}% | GPU Mem {:.0} MB",
        s.avg_gpu_pct, s.peak_gpu_pct, s.avg_gpu_mem_mb
    );
    println!(
        "CPU / RAM:  Wine CPU {:.1}% | Peak Game RSS {:.0} MB | Steam RSS {:.0} MB",
        s.avg_wine_cpu_pct, s.peak_wine_rss_mb, s.avg_steam_rss_mb
    );
    if s.avg_gpu_pct >= 92.0 {
        println!("Diagnosis:  GPU-BOUND -> Lower internal res, use --low-fx, or enable --metalfx 1.5.");
    } else if s.avg_wine_cpu_pct >= 260.0 && s.avg_gpu_pct < 80.0 {
        println!("Diagnosis:  CPU/SYNC-BOUND -> Test --mode dxmt (MSync), --mode metal4 --dx12, or --ignore-barriers.");
    } else if s.peak_wine_rss_mb + s.avg_steam_rss_mb > 9500.0 {
        println!("Diagnosis:  MEMORY PRESSURE (16GB unified) -> Use --direct and --gpu-guard.");
    }
    println!("=================================================================\n");
}

pub fn record_manual_bench(
    bench_dir: &Path,
    appid: &str,
    game_name: &str,
    mode: &str,
    avg_fps: f64,
    low_1pct: f64,
    avg_gpu: f64,
    notes: &str,
) -> Result<PathBuf, String> {
    fs::create_dir_all(bench_dir).map_err(|e| e.to_string())?;
    let ts = SystemTime::now()
        .duration_since(UNIX_EPOCH)
        .map(|d| d.as_secs())
        .unwrap_or(0);
    let ft = if avg_fps > 0.1 { 1000.0 / avg_fps } else { 0.0 };
    let p99 = if low_1pct > 0.1 {
        1000.0 / low_1pct
    } else {
        0.0
    };
    let summary = BenchmarkSummary {
        appid: appid.into(),
        game_name: game_name.into(),
        mode: mode.into(),
        timestamp: ts,
        duration_s: 0.0,
        hud_samples: 1,
        render_res: String::new(),
        avg_fps,
        low_1pct_fps: low_1pct,
        low_01pct_fps: low_1pct,
        avg_ft_ms: ft,
        p50_ft_ms: ft,
        p95_ft_ms: ft * 1.15,
        p99_ft_ms: p99,
        stutter_frames: 0,
        avg_gpu_pct: avg_gpu,
        peak_gpu_pct: avg_gpu,
        avg_gpu_mem_mb: 0.0,
        avg_wine_cpu_pct: 0.0,
        peak_wine_rss_mb: 0.0,
        avg_steam_rss_mb: 0.0,
        notes: notes.into(),
    };
    let path = bench_dir.join(format!("{}-{}-{}.json", appid, mode, ts));
    fs::write(&path, summary_to_json(&summary)).map_err(|e| e.to_string())?;
    Ok(path)
}

pub fn compare_benchmarks(bench_dir: &Path, appid: &str, as_json: bool) {
    let entries = match fs::read_dir(bench_dir) {
        Ok(e) => e,
        Err(_) => {
            if as_json {
                println!("[]");
            } else {
                println!("No benchmarks found yet in {}", bench_dir.display());
            }
            return;
        }
    };

    let prefix = format!("{}-", appid);
    let mut rows = Vec::new();
    for entry in entries.flatten() {
        let p = entry.path();
        if p.extension().and_then(|s| s.to_str()) != Some("json") {
            continue;
        }
        let name = p.file_name().and_then(|s| s.to_str()).unwrap_or("");
        if !name.starts_with(&prefix) {
            continue;
        }
        if let Ok(txt) = fs::read_to_string(&p) {
            rows.push(parse_summary_json(&txt));
        }
    }

    rows.sort_by_key(|r| r.timestamp);

    if as_json {
        print!("[");
        for (i, r) in rows.iter().enumerate() {
            if i > 0 {
                print!(",");
            }
            print!("{}", summary_to_json(r).trim());
        }
        println!("]");
        return;
    }

    if rows.is_empty() {
        println!("No benchmark runs recorded for AppID {} yet.", appid);
        return;
    }

    println!("\n=== Benchmark History for AppID {} ===", appid);
    println!(
        "{:<8} {:<10} {:>7} {:>7} {:>7} {:>8} {:>6} {:>7}  {}",
        "MODE", "RES", "AVG FPS", "1% LOW", "p95 ms", "STUTTR", "GPU %", "RAM MB", "NOTES"
    );
    println!("{}", "-".repeat(100));
    for r in &rows {
        let res = if r.render_res.is_empty() {
            "-"
        } else {
            &r.render_res
        };
        println!(
            "{:<8} {:<10} {:>7.1} {:>7.1} {:>7.2} {:>8} {:>5.1}% {:>7.0}  {}",
            r.mode,
            res,
            r.avg_fps,
            r.low_1pct_fps,
            r.p95_ft_ms,
            r.stutter_frames,
            r.avg_gpu_pct,
            r.peak_wine_rss_mb,
            r.notes
        );
    }
    println!();
}

fn json_str(txt: &str, key: &str) -> String {
    let pat = format!("\"{}\": \"", key);
    if let Some(i) = txt.find(&pat) {
        let rest = &txt[i + pat.len()..];
        if let Some(end) = rest.find('"') {
            return rest[..end].to_string();
        }
    }
    String::new()
}

fn json_num(txt: &str, key: &str) -> f64 {
    let pat = format!("\"{}\": ", key);
    if let Some(i) = txt.find(&pat) {
        let rest = &txt[i + pat.len()..];
        let end = rest
            .find(|c: char| !c.is_ascii_digit() && c != '.' && c != '-')
            .unwrap_or(rest.len());
        return rest[..end].parse::<f64>().unwrap_or(0.0);
    }
    0.0
}

pub fn parse_summary_json(txt: &str) -> BenchmarkSummary {
    BenchmarkSummary {
        appid: json_str(txt, "appid"),
        game_name: json_str(txt, "game_name"),
        mode: json_str(txt, "mode"),
        timestamp: json_num(txt, "timestamp") as u64,
        duration_s: json_num(txt, "duration_s"),
        hud_samples: json_num(txt, "hud_samples") as usize,
        render_res: json_str(txt, "render_res"),
        avg_fps: json_num(txt, "avg_fps"),
        low_1pct_fps: json_num(txt, "low_1pct_fps"),
        low_01pct_fps: json_num(txt, "low_01pct_fps"),
        avg_ft_ms: json_num(txt, "avg_ft_ms"),
        p50_ft_ms: json_num(txt, "p50_ft_ms"),
        p95_ft_ms: json_num(txt, "p95_ft_ms"),
        p99_ft_ms: json_num(txt, "p99_ft_ms"),
        stutter_frames: json_num(txt, "stutter_frames") as usize,
        avg_gpu_pct: json_num(txt, "avg_gpu_pct"),
        peak_gpu_pct: json_num(txt, "peak_gpu_pct"),
        avg_gpu_mem_mb: json_num(txt, "avg_gpu_mem_mb"),
        avg_wine_cpu_pct: json_num(txt, "avg_wine_cpu_pct"),
        peak_wine_rss_mb: json_num(txt, "peak_wine_rss_mb"),
        avg_steam_rss_mb: json_num(txt, "avg_steam_rss_mb"),
        notes: json_str(txt, "notes"),
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn parses_csv_and_computes_fps_percentiles() {
        let csv = "\
frame,elapsed_s,frametime_ms,width,height
1,0.016,16.667,1920,1080
2,0.033,16.667,1920,1080
3,0.050,16.667,1920,1080
4,0.083,33.333,1920,1080
5,1.200,900.000,1920,1080
";
        let (frames, res) = parse_m4bench_csv_str(csv);
        assert_eq!(res, "1920x1080");
        // Loading stall (900ms > 500ms) is filtered out
        assert_eq!(frames.len(), 4);

        let sum = compute_summary("1426210", "It Takes Two", "metal4", 10.0, &[], &frames, &res, "test");
        assert_eq!(sum.stutter_frames, 1);
        assert!(sum.avg_fps > 45.0 && sum.avg_fps < 55.0);
        assert!((sum.p50_ft_ms - 16.667).abs() < 0.01);

        let json = summary_to_json(&sum);
        let roundtrip = parse_summary_json(&json);
        assert_eq!(roundtrip.appid, "1426210");
        assert_eq!(roundtrip.render_res, "1920x1080");
        assert_eq!(roundtrip.stutter_frames, 1);
    }

    #[test]
    fn zero_fork_native_gpu_preflight_works() {
        let (gpu, mem) = check_preflight_gpu();
        assert!((0.0..=100.0).contains(&gpu));
        assert!(mem >= 0.0);
    }
}
