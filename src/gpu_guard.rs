use std::fs;
use std::path::{Path, PathBuf};
use std::process::Command;
use std::sync::atomic::{AtomicBool, AtomicI32, AtomicUsize, Ordering};
use std::thread;
use std::time::Duration;

use crate::telemetry::check_preflight_gpu;

const SIGSTOP: i32 = 17;
const SIGCONT: i32 = 19;
const MAX_TRACKED_PIDS: usize = 64;

extern "C" {
    fn kill(pid: i32, sig: i32) -> i32;
    fn signal(sig: i32, handler: extern "C" fn(i32)) -> usize;
    fn _exit(status: i32) -> !;
}

// Async-signal-safe PID storage (zero Mutex locking inside POSIX signal handlers)
static PAUSED_PIDS_COUNT: AtomicUsize = AtomicUsize::new(0);
static PAUSED_PIDS_SLOTS: [AtomicI32; MAX_TRACKED_PIDS] = {
    const ZERO: AtomicI32 = AtomicI32::new(0);
    [ZERO; MAX_TRACKED_PIDS]
};
static HANDLER_INSTALLED: AtomicBool = AtomicBool::new(false);

extern "C" fn handle_exit_signal(sig: i32) {
    let count = PAUSED_PIDS_COUNT
        .load(Ordering::Acquire)
        .min(MAX_TRACKED_PIDS);
    for slot in PAUSED_PIDS_SLOTS.iter().take(count) {
        let pid = slot.swap(0, Ordering::AcqRel);
        if pid > 1 {
            unsafe {
                kill(pid, SIGCONT);
            }
        }
    }
    PAUSED_PIDS_COUNT.store(0, Ordering::Release);
    unsafe {
        _exit(128 + sig);
    }
}

/// Hardcoded denylist: never pause macOS system daemons, messaging bridges,
/// terminals, IDEs, active downloaders, or the runner itself.
pub fn is_protected(cmd_lower: &str) -> bool {
    const PROTECTED: &[&str] = &[
        "whatsapp",
        "waconnect",
        "go-build",
        "antigravity",
        "windowserver",
        "finder.app",
        "dock.app",
        "systemuiserver",
        "loginwindow",
        "terminal.app",
        "iterm",
        "depotdownloader",
        "m4run",
        "wine",
        "steam",
        "coreaudio",
        "usbaudio",
        "bluetooth",
        "launchd",
        "vtdecoder",
        "stats.app",
    ];
    PROTECTED.iter().any(|p| cmd_lower.contains(p))
}

/// Safe allowlist of background Chromium/Electron GPU and renderer helpers that
/// suspend and resume cleanly with SIGSTOP/SIGCONT without losing open tabs.
pub fn is_safe_gpu_hog(cmd_lower: &str, cpu_pct: f64) -> bool {
    let is_chromium_helper = (cmd_lower.contains("browseros neo helper")
        || cmd_lower.contains("microsoft edge helper")
        || cmd_lower.contains("google chrome helper")
        || cmd_lower.contains("brave browser helper")
        || cmd_lower.contains("arc helper")
        || cmd_lower.contains("slack helper")
        || cmd_lower.contains("discord helper")
        || cmd_lower.contains("spotify helper"))
        && (cmd_lower.contains("--type=gpu-process")
            || (cmd_lower.contains("--type=renderer") && cpu_pct >= 2.0));

    let is_heavy_creative = cmd_lower.contains("rive early access") && cpu_pct >= 8.0;

    is_chromium_helper || is_heavy_creative
}

fn state_file_path() -> PathBuf {
    let home = std::env::var("HOME").unwrap_or_else(|_| "/tmp".into());
    PathBuf::from(home).join(".m4run/state/paused_pids.txt")
}

#[derive(Debug, Clone)]
pub struct PausedProc {
    pub pid: i32,
    pub label: String,
    pub cpu_pct: f64,
}

pub struct GpuGuard {
    paused: Vec<PausedProc>,
    state_file: PathBuf,
    gpu_before: f64,
    gpu_after: f64,
}

impl GpuGuard {
    /// Scan for safe background GPU hogs and suspend them cleanly until Drop.
    pub fn engage(dry_run: bool) -> Self {
        let state_file = state_file_path();
        let _ = resume_stale_from_disk(&state_file);

        let (gpu_before, mem_before) = check_preflight_gpu();
        let mut candidates = Vec::new();

        if let Ok(out) = Command::new("ps")
            .args(["-Ao", "pid=,pcpu=,args="])
            .output()
        {
            let txt = String::from_utf8_lossy(&out.stdout);
            for line in txt.lines() {
                let toks: Vec<&str> = line.trim().split_whitespace().collect();
                if toks.len() < 3 {
                    continue;
                }
                let pid: i32 = match toks[0].parse() {
                    Ok(p) if p > 1 => p,
                    _ => continue,
                };
                let cpu: f64 = toks[1].parse().unwrap_or(0.0);
                let full_cmd = toks[2..].join(" ");
                let lower = full_cmd.to_lowercase();

                if is_protected(&lower) {
                    continue;
                }
                if is_safe_gpu_hog(&lower, cpu) {
                    let role = if lower.contains("--type=gpu-process") {
                        "GPU"
                    } else if lower.contains("--type=renderer") {
                        "Renderer"
                    } else {
                        "App"
                    };
                    let app = if lower.contains("browseros") {
                        "BrowserOS"
                    } else if lower.contains("edge") {
                        "Edge"
                    } else if lower.contains("chrome") {
                        "Chrome"
                    } else if lower.contains("brave") {
                        "Brave"
                    } else if lower.contains("arc") {
                        "Arc"
                    } else if lower.contains("slack") {
                        "Slack"
                    } else if lower.contains("discord") {
                        "Discord"
                    } else if lower.contains("spotify") {
                        "Spotify"
                    } else {
                        "MediaApp"
                    };
                    candidates.push(PausedProc {
                        pid,
                        label: format!("{} ({})", app, role),
                        cpu_pct: cpu,
                    });
                    if candidates.len() >= MAX_TRACKED_PIDS {
                        break;
                    }
                }
            }
        }

        if candidates.is_empty() {
            println!(
                "  [gpu-guard] No heavy background browser GPU hogs found (M4 GPU: {:.0}%, {:.0} MB).",
                gpu_before, mem_before
            );
            return Self {
                paused: Vec::new(),
                state_file,
                gpu_before,
                gpu_after: gpu_before,
            };
        }

        if dry_run {
            println!(
                "  [gpu-guard DRY-RUN] Current M4 GPU: {:.0}% ({:.0} MB). Would safely pause {} process(es):",
                gpu_before,
                mem_before,
                candidates.len()
            );
            for p in &candidates {
                println!(
                    "    - PID {:<6} {:<22} ({:.1}% CPU)",
                    p.pid, p.label, p.cpu_pct
                );
            }
            return Self {
                paused: Vec::new(),
                state_file,
                gpu_before,
                gpu_after: gpu_before,
            };
        }

        if !HANDLER_INSTALLED.swap(true, Ordering::SeqCst) {
            unsafe {
                signal(2, handle_exit_signal);
                signal(15, handle_exit_signal);
            }
        }

        // Persist PIDs to disk BEFORE sending SIGSTOP so `m4run resume` can always recover
        if let Some(parent) = state_file.parent() {
            let _ = fs::create_dir_all(parent);
        }
        let pid_lines: String = candidates.iter().map(|p| format!("{}\n", p.pid)).collect();
        let _ = fs::write(&state_file, pid_lines);

        let mut actually_paused = Vec::with_capacity(candidates.len());
        for p in candidates {
            let rc = unsafe { kill(p.pid, SIGSTOP) };
            if rc == 0 {
                let idx = actually_paused.len();
                if idx < MAX_TRACKED_PIDS {
                    PAUSED_PIDS_SLOTS[idx].store(p.pid, Ordering::Release);
                }
                actually_paused.push(p);
            }
        }
        PAUSED_PIDS_COUNT.store(actually_paused.len(), Ordering::Release);

        // Allow WindowServer/Metal 500 ms to drain queued browser frames, then re-measure GPU
        thread::sleep(Duration::from_millis(500));
        let (gpu_after, mem_after) = check_preflight_gpu();

        println!(
            "  [gpu-guard] Safely paused {} background GPU process(es) (auto-resumes on exit):",
            actually_paused.len()
        );
        for p in &actually_paused {
            println!(
                "    - PID {:<6} {:<22} ({:.1}% CPU)",
                p.pid, p.label, p.cpu_pct
            );
        }
        println!(
            "  [gpu-guard] M4 GPU load: {:.0}% -> {:.0}% (freed {:.0}% GPU headroom | GPU mem {:.0} MB)",
            gpu_before,
            gpu_after,
            (gpu_before - gpu_after).max(0.0),
            mem_after
        );

        Self {
            paused: actually_paused,
            state_file,
            gpu_before,
            gpu_after,
        }
    }

    pub fn release(&mut self) {
        if self.paused.is_empty() {
            return;
        }
        let count = self.paused.len();
        for (i, p) in self.paused.drain(..).enumerate() {
            if i < MAX_TRACKED_PIDS {
                PAUSED_PIDS_SLOTS[i].store(0, Ordering::Release);
            }
            unsafe {
                kill(p.pid, SIGCONT);
            }
        }
        PAUSED_PIDS_COUNT.store(0, Ordering::Release);
        let _ = fs::remove_file(&self.state_file);
        println!(
            "[gpu-guard] Resumed all {} background process(es) cleanly (was {:.0}% -> {:.0}% GPU during game).",
            count, self.gpu_before, self.gpu_after
        );
    }
}

impl Drop for GpuGuard {
    fn drop(&mut self) {
        self.release();
    }
}

pub fn resume_stale_from_disk(state_file: &Path) -> usize {
    let txt = match fs::read_to_string(state_file) {
        Ok(t) => t,
        Err(_) => return 0,
    };
    let mut n = 0;
    for line in txt.lines() {
        if let Ok(pid) = line.trim().parse::<i32>() {
            if pid > 1 {
                unsafe {
                    kill(pid, SIGCONT);
                }
                n += 1;
            }
        }
    }
    let _ = fs::remove_file(state_file);
    n
}

pub fn cmd_resume_all() {
    let n = resume_stale_from_disk(&state_file_path());
    if n > 0 {
        println!("[gpu-guard] Resumed {} paused process(es).", n);
    } else {
        println!("[gpu-guard] No paused background processes found.");
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn never_pauses_protected_processes() {
        let protected = [
            "/Applications/WhatsApp.app/Contents/MacOS/WhatsApp",
            "/Users/dev/.waconnect/waconnect-server",
            "/System/Library/PrivateFrameworks/SkyLight.framework/Resources/WindowServer -daemon",
            "/Applications/Antigravity.app/Contents/Frameworks/Antigravity Helper.app/Contents/MacOS/Antigravity Helper --type=gpu-process",
            "/Users/dev/.m4run/tools/depotdownloader/DepotDownloader -app 1426210",
            "/Users/dev/.m4run/engines/gptk4/wine64 ItTakesTwo.exe",
        ];
        for cmd in protected {
            assert!(
                is_protected(&cmd.to_lowercase()),
                "Expected protected: {}",
                cmd
            );
        }
    }

    #[test]
    fn detects_safe_browser_gpu_helpers_only() {
        let gpu = "/Applications/Google Chrome.app/Contents/Frameworks/Google Chrome Helper.app/Contents/MacOS/Google Chrome Helper --type=gpu-process";
        assert!(is_safe_gpu_hog(&gpu.to_lowercase(), 0.5));

        let idle_tab = "/Applications/Google Chrome.app/Contents/Frameworks/Google Chrome Helper (Renderer).app/Contents/MacOS/Google Chrome Helper (Renderer) --type=renderer";
        assert!(!is_safe_gpu_hog(&idle_tab.to_lowercase(), 0.4));
        assert!(is_safe_gpu_hog(&idle_tab.to_lowercase(), 14.2));
    }
}
