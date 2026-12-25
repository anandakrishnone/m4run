mod apfs;
mod engine;
mod gpu_guard;
mod native;
mod profile;
mod telemetry;

use std::env;
use std::fs;
use std::path::Path;
use std::process::{Command, Stdio};
use std::thread;
use std::time::Duration;

use engine::{
    any_wineserver_running, apply_ue_60fps_tuning, build_wine_command, clone_game_prefix,
    init_prefix, kill_wineserver, tune_deaths_door_config, wire_shared_steam_links, RunMode,
    RuntimePaths,
};
use gpu_guard::{cmd_resume_all, GpuGuard};
use native::{has_wineserver_running, read_gpu_stats, read_power_state};
use profile::{list_all_profiles, scaffold_profile, GameProfile};
use telemetry::{
    check_preflight_gpu, compare_benchmarks, print_summary, record_manual_bench, TelemetrySession,
};

fn print_help() {
    println!(
        r#"m4run v0.1.0 - Apple Silicon M4 60 FPS Steam Game Runner & Profiler

USAGE:
  m4run doctor                                Check hardware, engines, DXMT, Metal 4, Steam, prefixes
  m4run init                                  Build raw-base & dxmt-base prefixes
  m4run init-dxmt                             Rebuild WineCX 24.0.7 + MSync + DXMT v0.81 prefix
  m4run download <appid> [--qr | --user <u>]  Download Windows Steam game natively (ARM64, 16 streams)
  m4run profiles                              List all configured game profiles and install status
  m4run profile init <appid> [--name "..."] [--engine "..."] [--backend dxmt|metal4]
                                              Scaffold a new profiles/<appid>.toml template
  m4run profile validate [appid]              Validate one or all game profile TOML files
  m4run clone <appid> --mode <raw|dxmt|tuned|metal4>
                                              Create 0-byte APFS clonefile prefix for a game
  m4run tune <appid> [--mode metal4] [--res 1920x1080] [--uncap] [--low-fx]
                                              Write Unreal Engine GameUserSettings.ini + Engine.ini
  m4run run <appid> [--mode <raw|dxmt|tuned|metal4>] [--gpu-guard] [--dx12] [--msync]
                    [--uncap] [--triple-buffer] [--pace <fps>] [--max-fps <fps>] [--metalfx 1.5]
                    [--ignore-barriers] [--low-fx] [--res 1920x1080] [--direct] [--no-hud] [--notes "..."]
                                              Launch game with live M4 telemetry & nanosecond frame hook
  m4run gpu-guard [--dry-run]                 Preview or self-test safe background GPU pause/resume
  m4run resume                                Resume any background processes paused by gpu-guard
  m4run compare <appid> [--json]              Print side-by-side benchmark table (or JSON for agents)
  m4run record <appid> --mode <mode> --fps <avg> [--low <1pct>] [--gpu <pct>] [--notes "..."]
                                              Record a manual benchmark entry
  m4run kill                                  Stop all running Wine/Steam processes cleanly
"#
    );
}

fn cmd_doctor(paths: &RuntimePaths) {
    println!("=== m4run Hardware & Stack Doctor ===");
    let check_cmd = |bin: &str, args: &[&str]| -> String {
        Command::new(bin)
            .args(args)
            .output()
            .map(|o| String::from_utf8_lossy(&o.stdout).trim().to_string())
            .unwrap_or_else(|_| "unknown".into())
    };
    let cpu = check_cmd("sysctl", &["-n", "machdep.cpu.brand_string"]);
    let p_cores = check_cmd("sysctl", &["-n", "hw.perflevel0.physicalcpu"]);
    let e_cores = check_cmd("sysctl", &["-n", "hw.perflevel1.physicalcpu"]);
    let mem_b: u64 = check_cmd("sysctl", &["-n", "hw.memsize"]).parse().unwrap_or(0);
    let macos = check_cmd("sw_vers", &["-productVersion"]);
    let rosetta_ok = Command::new("arch")
        .args(["-x86_64", "/usr/bin/true"])
        .status()
        .map(|s| s.success())
        .unwrap_or(false);

    println!(
        "Hardware:    {} ({}P + {}E cores) | {} GB Unified RAM | macOS {}",
        cpu,
        p_cores,
        e_cores,
        mem_b / (1024 * 1024 * 1024),
        macos
    );
    println!(
        "Rosetta 2:   {}",
        if rosetta_ok { "OK" } else { "MISSING" }
    );
    let pwr = read_power_state();
    let gpu = read_gpu_stats().unwrap_or_default();
    println!(
        "Thermal/Pwr: {} | Low Power Mode: {} | Live M4 GPU: {:.0}% ({:.0} MB)",
        pwr.thermal_label(),
        if pwr.low_power_mode != 0 {
            "ON (WARNING: throttling GPU clocks!)"
        } else {
            "OFF"
        },
        gpu.gpu_util_pct,
        gpu.gpu_mem_mb
    );

    let mark = |p: &Path| if p.exists() { "OK" } else { "MISSING" };
    println!(
        "Wine RAW:    [{}] {}",
        mark(&paths.wine_bin(RunMode::Raw)),
        paths.wine_bin(RunMode::Raw).display()
    );
    println!(
        "Wine DXMT:   [{}] {}",
        mark(&paths.wine_bin(RunMode::Dxmt)),
        paths.wine_bin(RunMode::Dxmt).display()
    );
    println!(
        "GPTK 3.0:    [{}] {}",
        mark(&paths.wine_bin(RunMode::Tuned)),
        paths.wine_bin(RunMode::Tuned).display()
    );
    println!(
        "GPTK 4/MTL4: [{}] {}",
        mark(&paths.wine_bin(RunMode::Metal4)),
        paths.wine_bin(RunMode::Metal4).display()
    );
    println!(
        "D3DMetal 4:  [{}] {}",
        mark(&paths.gptk4_root.join("lib/external/D3DMetal.framework")),
        paths.gptk4_root.join("lib/external/D3DMetal.framework").display()
    );
    println!(
        "Bench Hook:  [{}] {}",
        mark(&paths.bench_dylib),
        paths.bench_dylib.display()
    );
    println!(
        "DXMT v0.81:  [{}] {}",
        mark(&paths.dxmt_root.join("x86_64-windows/d3d11.dll")),
        paths.dxmt_root.display()
    );
    println!(
        "Steam Win:   [{}] {}",
        mark(&paths.steam_client_dir.join("steam.exe")),
        paths.steam_client_dir.join("steam.exe").display()
    );
    println!(
        "raw-base:    [{}] {}",
        mark(&paths.prefixes_dir.join("raw-base")),
        paths.prefixes_dir.join("raw-base").display()
    );
    println!(
        "dxmt-base:   [{}] {}",
        mark(&paths.prefixes_dir.join("dxmt-base")),
        paths.prefixes_dir.join("dxmt-base").display()
    );
    println!(
        "m4-base:     [{}] {}",
        mark(&paths.prefixes_dir.join("m4-base")),
        paths.prefixes_dir.join("m4-base").display()
    );
    println!(
        "DepotDL:     [{}] {}",
        mark(&paths.depot_downloader),
        paths.depot_downloader.display()
    );

    // Check It Takes Two installation status
    let itt = GameProfile::load_or_default(&paths.profiles_dir, "1426210");
    match itt.game_dir(&paths.shared_steamapps) {
        Some(dir) => println!("It Takes Two:[INSTALLED] {}", dir.display()),
        None => println!(
            "It Takes Two:[NOT INSTALLED] expected under {}",
            paths.shared_steamapps.join("common").display()
        ),
    }
}

fn cmd_download(paths: &RuntimePaths, appid: &str, username: Option<String>) -> Result<(), String> {
    if !paths.depot_downloader.exists() {
        return Err(format!(
            "DepotDownloader missing at {}",
            paths.depot_downloader.display()
        ));
    }
    let profile = GameProfile::load_or_default(&paths.profiles_dir, appid);
    let dir_name = if !profile.install_dir_name.is_empty() {
        profile.install_dir_name.clone()
    } else {
        format!("app_{}", appid)
    };
    let target_dir = paths.shared_steamapps.join("common").join(&dir_name);
    fs::create_dir_all(&target_dir).map_err(|e| e.to_string())?;

    println!("================================================================");
    println!("  m4run NATIVE ARM64 STEAM DOWNLOADER");
    println!("  Game:        {} (AppID {})", profile.name, appid);
    println!("  Target Dir:  {}", target_dir.display());
    println!("  Platform:    Windows x64 (16 parallel CDN streams)");
    println!("================================================================\n");

    let mut cmd = Command::new(&paths.depot_downloader);
    cmd.args([
        "-app",
        appid,
        "-os",
        "windows",
        "-osarch",
        "64",
        "-language",
        "english",
        "-max-downloads",
        "16",
        "-remember-password",
        "-dir",
    ]);
    cmd.arg(&target_dir);

    match username {
        Some(u) => {
            cmd.args(["-username", &u]);
        }
        None => {
            cmd.arg("-qr");
        }
    }

    let st = cmd.status().map_err(|e| e.to_string())?;
    if !st.success() {
        return Err(format!("DepotDownloader exited with {:?}", st.code()));
    }

    // Write minimal appmanifest_<appid>.acf so Steam also recognizes the installed game!
    let manifest_path = paths
        .shared_steamapps
        .join(format!("appmanifest_{}.acf", appid));
    if !manifest_path.exists() {
        let acf = format!(
            "\"AppState\"\n{{\n\t\"appid\"\t\t\"{}\"\n\t\"Universe\"\t\t\"1\"\n\t\"name\"\t\t\"{}\"\n\t\"StateFlags\"\t\t\"4\"\n\t\"installdir\"\t\t\"{}\"\n}}\n",
            appid, profile.name, dir_name
        );
        let _ = fs::write(&manifest_path, acf);
    }

    println!(
        "\n[OK] {} downloaded cleanly to {}",
        profile.name,
        target_dir.display()
    );
    Ok(())
}

fn cmd_install_steam(paths: &RuntimePaths) -> Result<(), String> {
    if !paths.steam_installer.exists() {
        return Err(format!(
            "SteamSetup.exe missing at {}",
            paths.steam_installer.display()
        ));
    }
    let prefix = paths.prefixes_dir.join("m4-base");
    if !prefix.exists() {
        return Err("Run `m4run init` first.".into());
    }
    wire_shared_steam_links(paths, &prefix)?;
    println!("==> Running SteamSetup.exe silently into shared ~/.m4run/steam-client...");
    let mut cmd = build_wine_command(paths, RunMode::Tuned, &prefix, None, None, false);
    cmd.arg(&paths.steam_installer).arg("/S");
    let st = cmd.status().map_err(|e| e.to_string())?;
    if !st.success() {
        return Err(format!("SteamSetup.exe exited with {:?}", st.code()));
    }
    // Wait briefly for SteamSetup child processes to finish extracting
    for _ in 0..30 {
        if paths.steam_client_dir.join("steam.exe").exists() {
            break;
        }
        thread::sleep(Duration::from_secs(1));
    }
    if paths.steam_client_dir.join("steam.exe").exists() {
        println!(
            "[OK] Windows Steam installed at {}",
            paths.steam_client_dir.join("steam.exe").display()
        );
        Ok(())
    } else {
        Err("SteamSetup finished, but steam.exe was not found in ~/.m4run/steam-client. Run `m4run steam` or interactive installer.".into())
    }
}

fn cmd_steam(paths: &RuntimePaths, mode: RunMode, minimal: bool) -> Result<(), String> {
    let prefix = paths.prefix_for(mode, None);
    let steam_exe = paths.steam_client_dir.join("steam.exe");
    if !steam_exe.exists() {
        return Err("Windows Steam not installed yet. Run `m4run install-steam` first.".into());
    }
    wire_shared_steam_links(paths, &prefix)?;

    println!(
        "==> Launching Windows Steam (mode={}, minimal={})...",
        mode.as_str(),
        minimal
    );
    // CRITICAL CrossOver-grade fix:
    // Never inject DXMT / nvapi64 / MetalFX / Rosetta AVX into Chromium (steamwebhelper.exe)!
    // Always run the Steam client launcher itself with builtin d3d11/dxgi and nvapi64 disabled;
    // games still get full DXMT/MetalFX via their own launch overrides.
    // Give Steam CEF real DXMT (D3D11 -> Metal) so Chromium ANGLE gets GLES 3.0+ (no black window!),
    // while keeping nvapi64/nvngx disabled and MetalFX/AVX off so libcef never crashes.
    let mut cmd = build_wine_command(paths, mode, &prefix, None, Some(1.0), false);
    cmd.env("DXMT_METALFX_SPATIAL_SWAPCHAIN", "0");
    cmd.env("ROSETTA_ADVERTISE_AVX", "0");
    cmd.env(
        "WINEDLLOVERRIDES",
        "d3d11,dxgi,d3d10core,winemetal=n,b;nvapi64,nvngx,mscoree,mshtml=d",
    );
    cmd.arg("C:\\Program Files (x86)\\Steam\\steam.exe");
    let steam_args = [
        "-noverifyfiles",
        "-cef-disable-gpu",
        "-cef-disable-sandbox",
        "-tcp",
    ];
    if minimal {
        cmd.args(["-silent", "-nofriendsui", "-nochatui"]);
    }
    cmd.args(steam_args);
    let st = cmd.status().map_err(|e| e.to_string())?;
    println!("[info] Steam exited with {:?}", st.code());
    Ok(())
}

fn cmd_run(
    paths: &RuntimePaths,
    appid: &str,
    mode_opt: Option<RunMode>,
    metalfx_opt: Option<f32>,
    res_override: Option<String>,
    direct_flag: bool,
    via_steam_flag: bool,
    keep_steam: bool,
    hud: bool,
    uncap_flag: bool,
    triple_buffer_flag: bool,
    pace_fps: Option<u32>,
    ignore_barriers_flag: bool,
    low_fx: bool,
    max_fps: Option<u32>,
    gpu_guard_enabled: bool,
    force_dx12: bool,
    use_msync: bool,
    notes: String,
) -> Result<(), String> {
    let profile = GameProfile::load_or_default(&paths.profiles_dir, appid);
    let mode = match mode_opt {
        Some(m) => m,
        None => RunMode::from_str(&profile.preferred_backend).unwrap_or(RunMode::Dxmt),
    };
    let direct = if via_steam_flag {
        false
    } else if direct_flag {
        true
    } else {
        profile.direct_launch && !profile.exe_rel_path.is_empty()
    };
    let metalfx = metalfx_opt.or_else(|| {
        if profile.metalfx_scale > 1.01 {
            Some(profile.metalfx_scale)
        } else {
            None
        }
    });
    let uncap = uncap_flag || (mode != RunMode::Raw && profile.uncap_displaysync);
    let triple_buffer = triple_buffer_flag || (mode != RunMode::Raw && profile.triple_buffer);
    let ignore_barriers = ignore_barriers_flag || profile.ignore_barriers;

    let prefix = paths.prefix_for(mode, Some(appid));
    if !prefix.exists() {
        return Err(format!(
            "Prefix {} does not exist. Run `m4run init` or `m4run init-dxmt` first.",
            prefix.display()
        ));
    }
    wire_shared_steam_links(paths, &prefix)?;

    // Only stop wineservers when one is actually active (unless --keep-steam reuses live Steam IPC)
    if !keep_steam && any_wineserver_running() {
        kill_wineserver(paths, RunMode::Raw, &paths.prefixes_dir.join("raw-base"));
        kill_wineserver(paths, RunMode::Dxmt, &paths.prefixes_dir.join("dxmt-base"));
        kill_wineserver(paths, RunMode::Tuned, &paths.prefixes_dir.join("m4-base"));
        kill_wineserver(paths, RunMode::Metal4, &paths.prefixes_dir.join("m4-base"));
    }

    if (mode == RunMode::Tuned || mode == RunMode::Metal4 || mode == RunMode::Dxmt)
        && profile.ue_config_subpath.is_some()
    {
        match apply_ue_60fps_tuning(&prefix, &profile, res_override.as_deref(), uncap_flag, low_fx)
        {
            Ok(p) => println!(
                "[{}] Applied UE4 GameUserSettings.ini + Engine.ini -> {}",
                mode.as_str(),
                p.display()
            ),
            Err(e) => eprintln!("[warn] Could not apply UE4 config: {}", e),
        }
    }

    // Apply Death's Door config tuning if requested
    if appid == "894020" && (uncap_flag || res_override.is_some() || low_fx) {
        match tune_deaths_door_config(&prefix, res_override.as_deref(), uncap_flag, low_fx) {
            Ok(p) => println!(
                "[tune] Wrote Death's Door config (res={}, uncap={}, low_fx={}) -> {}",
                res_override.as_deref().unwrap_or("1920x1080"),
                uncap_flag,
                low_fx,
                p.display()
            ),
            Err(e) => eprintln!("[warn] Could not tune Death's Door config: {}", e),
        }
    }

    let _ = fs::create_dir_all(&paths.benchmarks_dir);
    let ts_now = std::time::SystemTime::now()
        .duration_since(std::time::UNIX_EPOCH)
        .map(|d| d.as_secs())
        .unwrap_or(0);
    let frames_csv = paths
        .benchmarks_dir
        .join(format!("frames-{}-{}-{}.csv", appid, mode.as_str(), ts_now));

    println!("================================================================");
    println!("  m4run LAUNCH: {} (AppID {})", profile.name, appid);
    println!("  Mode:         {}", mode.as_str().to_uppercase());
    println!(
        "  Engine:       {}",
        match mode {
            RunMode::Raw => "Stock Wine Staging 11.23 (WineD3D OpenGL 4.1, NO ESync, NO D3DMetal)",
            RunMode::Dxmt => "Wine 10.0 (Sikarugir) + Native Mach MSync + DXMT v0.81 (1-hop DX11 -> Metal + MetalFX)",
            RunMode::Tuned => "GPTK 3.0 (CrossOver Wine32on64 + Apple D3DMetal 3.0 + ESync + AVX + MetalFX)",
            RunMode::Metal4 => "GPTK 4 (CrossOver Wine32on64 + Apple D3DMetal 4.0b4 + D3DM_MTL4=1 + ESync)",
        }
    );
    println!(
        "  Frametime:    {} -> {}",
        if paths.bench_dylib.exists() {
            "libm4bench.dylib (nanosecond CAMetalLayer hook)"
        } else {
            "fallback"
        },
        frames_csv.display()
    );
    println!("  Metal HUD:    {}", if hud { "ENABLED (top-right FPS + frametime)" } else { "OFF" });
    let _gpu_guard = if gpu_guard_enabled {
        Some(GpuGuard::engage(false))
    } else {
        None
    };

    let pwr = read_power_state();
    if pwr.low_power_mode != 0 {
        println!("  [WARN] macOS Low Power Mode is ON! Turn it off in System Settings -> Battery for full M4 GPU clocks.");
    }
    if pwr.thermal_state >= 2 {
        println!(
            "  [WARN] macOS Thermal State is '{}' - M4 GPU clocks may throttle.",
            pwr.thermal_label()
        );
    }

    let (pre_gpu, pre_mem) = check_preflight_gpu();
    if pre_gpu >= 20.0 {
        println!(
            "  [WARN] Background M4 GPU load BEFORE launch: {:.0}% ({:.0} MB GPU mem)! Pass --gpu-guard to auto-pause.",
            pre_gpu, pre_mem
        );
    } else {
        println!(
            "  Pre-flight:   M4 GPU idle ({:.0}%, {:.0} MB GPU mem) - clean headroom!",
            pre_gpu, pre_mem
        );
    }
    println!("================================================================");

    let session = TelemetrySession::start(appid, mode.as_str());

    let inject_bench = |cmd: &mut Command| {
        if paths.bench_dylib.exists() {
            cmd.env("DYLD_INSERT_LIBRARIES", &paths.bench_dylib);
            cmd.env("M4BENCH_FRAMES_CSV", &frames_csv);
            if uncap {
                cmd.env("M4BENCH_NO_DISPLAYSYNC", "1");
            }
            if triple_buffer {
                cmd.env("M4BENCH_TRIPLE_BUFFER", "1");
            }
            if let Some(target) = pace_fps {
                cmd.env("M4BENCH_TARGET_FPS", target.to_string());
            }
        }
        if use_msync {
            cmd.env("WINEMSYNC", "1");
            cmd.env("WINEESYNC", "0");
        }
        if ignore_barriers {
            cmd.env("D3DM_IGNORE_D3D11_RENDER_BARRIERS", "1");
        }
        if let Some(cap) = max_fps {
            cmd.env("D3DM_MAX_FPS", cap.to_string());
        }
    };

    let status = if direct {
        let game_dir = profile.game_dir(&paths.shared_steamapps).ok_or_else(|| {
            format!(
                "Game {} not found in {}",
                profile.name,
                paths.shared_steamapps.join("common").display()
            )
        })?;
        let exe = game_dir.join(&profile.exe_rel_path);
        if !exe.exists() {
            return Err(format!("Executable not found: {}", exe.display()));
        }
        let mut cmd = build_wine_command(paths, mode, &prefix, Some(&profile), metalfx, hud);
        inject_bench(&mut cmd);
        cmd.env("SteamAppId", appid);
        cmd.env("SteamGameId", appid);
        let root_appid_txt = game_dir.join("steam_appid.txt");
        let exe_dir = exe.parent().unwrap_or(&game_dir);
        let exe_appid_txt = exe_dir.join("steam_appid.txt");
        if root_appid_txt.exists() && !exe_appid_txt.exists() {
            let _ = fs::copy(&root_appid_txt, &exe_appid_txt);
        }
        cmd.current_dir(exe_dir);
        cmd.arg(&exe);
        let filtered_args: Vec<&String> = profile
            .launch_args
            .iter()
            .filter(|a| {
                // Never pass -dx12 to DX11-only backends (raw WineD3D / DXMT)
                !(a.eq_ignore_ascii_case("-dx12")
                    && matches!(mode, RunMode::Raw | RunMode::Dxmt))
            })
            .collect();
        cmd.args(&filtered_args);
        if force_dx12 && !filtered_args.iter().any(|a| a.eq_ignore_ascii_case("-dx12")) {
            cmd.arg("-dx12");
        }
        cmd.status().map_err(|e| e.to_string())?
    } else {
        let steam_exe = paths.steam_client_dir.join("steam.exe");
        if !steam_exe.exists() {
            return Err("Windows Steam not installed yet. Run `m4run install-steam` first.".into());
        }
        let mut cmd = build_wine_command(paths, mode, &prefix, Some(&profile), metalfx, hud);
        inject_bench(&mut cmd);
        cmd.arg("C:\\Program Files (x86)\\Steam\\steam.exe");
        cmd.args([
            "-silent",
            "-no-dwrite",
            "-nofriendsui",
            "-nochatui",
            "-noverifyfiles",
            "-nobootstrapupdate",
            "-skipinitialbootstrap",
            "-norepairfiles",
            "-overridepackageurl",
            "-cef-disable-gpu",
            "-cef-disable-sandbox",
            "-applaunch",
            appid,
        ]);
        cmd.args(&profile.launch_args);
        if force_dx12 {
            cmd.arg("-dx12");
        }
        cmd.status().map_err(|e| e.to_string())?
    };

    drop(_gpu_guard);

    println!("[info] Process exited with {:?}", status.code());
    let (summary, saved) = session.stop_and_save(
        &paths.benchmarks_dir,
        appid,
        &profile.name,
        mode.as_str(),
        &notes,
        Some(&frames_csv),
    )?;
    print_summary(&summary);
    println!("Saved telemetry -> {}", saved.display());
    Ok(())
}

fn cmd_kill(paths: &RuntimePaths) {
    kill_wineserver(paths, RunMode::Raw, &paths.prefixes_dir.join("raw-base"));
    kill_wineserver(paths, RunMode::Tuned, &paths.prefixes_dir.join("m4-base"));
    if let Ok(entries) = fs::read_dir(&paths.prefixes_dir) {
        for e in entries.flatten() {
            kill_wineserver(paths, RunMode::Raw, &e.path());
            kill_wineserver(paths, RunMode::Tuned, &e.path());
        }
    }
    let _ = Command::new("pkill")
        .args(["-f", "steam.exe|wineserver|ItTakesTwo"])
        .stdout(Stdio::null())
        .stderr(Stdio::null())
        .status();
    println!("[OK] Stopped all m4run Wine/Steam processes.");
}

fn flag_val(args: &[String], name: &str) -> Option<String> {
    for i in 0..args.len() {
        if args[i] == name && i + 1 < args.len() {
            return Some(args[i + 1].clone());
        }
    }
    None
}

fn has_flag(args: &[String], name: &str) -> bool {
    args.iter().any(|a| a == name)
}

fn run_cli(args: &[String]) -> Result<(), String> {
    let paths = RuntimePaths::discover();
    match args[1].as_str() {
        "doctor" => {
            cmd_doctor(&paths);
            Ok(())
        }
        "init-dxmt" => {
            let p = paths.prefixes_dir.join("dxmt-base");
            let _ = fs::remove_dir_all(&p);
            init_prefix(&paths, RunMode::Dxmt)?;
            println!("\n[READY] WineCX 24.0.7 + Native Mach MSync + DXMT v0.81 initialized.");
            Ok(())
        }
        "init" => {
            init_prefix(&paths, RunMode::Raw)?;
            init_prefix(&paths, RunMode::Dxmt)?;
            println!("\n[ALL READY] raw-base (WineD3D) and dxmt-base (Wine 11.23 + DXMT v0.81) initialized.");
            Ok(())
        }
        "download" => {
            if args.len() < 3 {
                Err("Usage: m4run download <appid> [--user <steam_username>]".into())
            } else {
                let appid = &args[2];
                let user = flag_val(args, "--user");
                cmd_download(&paths, appid, user)
            }
        }
        "install-steam" => cmd_install_steam(&paths),
        "steam" => {
            let mode = match flag_val(args, "--mode") {
                Some(m) => RunMode::from_str(&m)?,
                None => RunMode::Tuned,
            };
            let minimal = has_flag(args, "--minimal");
            cmd_steam(&paths, mode, minimal)
        }
        "clone" => {
            if args.len() < 3 {
                Err("Usage: m4run clone <appid> --mode <raw|dxmt|tuned>".into())
            } else {
                let appid = &args[2];
                let mode_s = flag_val(args, "--mode").unwrap_or_else(|| "tuned".into());
                let mode = RunMode::from_str(&mode_s)?;
                clone_game_prefix(&paths, appid, mode).map(|_| ())
            }
        }
        "tune" => {
            if args.len() < 3 {
                Err("Usage: m4run tune <appid> [--mode tuned] [--res 1920x1080] [--uncap] [--low-fx]".into())
            } else {
                let appid = &args[2];
                let mode_s = flag_val(args, "--mode").unwrap_or_else(|| "tuned".into());
                let mode = RunMode::from_str(&mode_s)?;
                let res = flag_val(args, "--res");
                let uncap = has_flag(args, "--uncap");
                let low_fx = has_flag(args, "--low-fx");
                let profile = GameProfile::load_or_default(&paths.profiles_dir, appid);
                let prefix = paths.prefix_for(mode, Some(appid));
                apply_ue_60fps_tuning(&prefix, &profile, res.as_deref(), uncap, low_fx).map(|p| {
                    println!("[OK] Wrote 60 FPS UE4 GameUserSettings.ini + Engine.ini -> {}", p.display());
                })
            }
        }
        "gpu-guard" => {
            let dry = has_flag(args, "--dry-run");
            let mut g = GpuGuard::engage(dry);
            if !dry {
                println!("  Holding pause for 3 seconds to measure clean M4 GPU headroom...");
                thread::sleep(Duration::from_secs(3));
                g.release();
            }
            Ok(())
        }
        "resume" => {
            cmd_resume_all();
            Ok(())
        }
        "status" => {
            let gpu = read_gpu_stats().unwrap_or_default();
            let pwr = read_power_state();
            let wine_live = has_wineserver_running();
            let as_json = has_flag(args, "--json");
            if as_json {
                println!(
                    "{{\"gpu_util_pct\":{:.1},\"renderer_pct\":{:.1},\"tiler_pct\":{:.1},\"gpu_mem_mb\":{:.1},\"thermal_state\":{},\"thermal_label\":\"{}\",\"low_power_mode\":{},\"wine_active\":{},\"engines\":{{\"raw\":{},\"dxmt\":{},\"tuned\":{},\"metal4\":{}}}}}",
                    gpu.gpu_util_pct,
                    gpu.renderer_pct,
                    gpu.tiler_pct,
                    gpu.gpu_mem_mb,
                    pwr.thermal_state,
                    pwr.thermal_label(),
                    pwr.low_power_mode != 0,
                    wine_live,
                    paths.wine_bin(RunMode::Raw).exists(),
                    paths.wine_bin(RunMode::Dxmt).exists(),
                    paths.wine_bin(RunMode::Tuned).exists(),
                    paths.wine_bin(RunMode::Metal4).exists(),
                );
            } else {
                println!(
                    "GPU: {:.0}% ({:.0} MB) | Thermal: {} | Low Power: {} | Wine Active: {}",
                    gpu.gpu_util_pct,
                    gpu.gpu_mem_mb,
                    pwr.thermal_label(),
                    if pwr.low_power_mode != 0 { "ON" } else { "OFF" },
                    if wine_live { "yes" } else { "no" }
                );
            }
            Ok(())
        }
        "profiles" => {
            let list = list_all_profiles(&paths.profiles_dir);
            let as_json = has_flag(args, "--json");
            if as_json {
                print!("[");
                for (i, p) in list.iter().enumerate() {
                    if i > 0 {
                        print!(",");
                    }
                    let inst = p.game_dir(&paths.shared_steamapps).is_some();
                    let esc = |s: &str| s.replace('\\', "\\\\").replace('"', "\\\"");
                    print!(
                        "{{\"appid\":\"{}\",\"name\":\"{}\",\"engine\":\"{}\",\"graphics_api\":\"{}\",\"preferred_backend\":\"{}\",\"sync\":\"{}\",\"target_fps\":{},\"internal_res\":\"{}\",\"metalfx_scale\":{:.2},\"direct_launch\":{},\"uncap_displaysync\":{},\"triple_buffer\":{},\"ignore_barriers\":{},\"status\":\"{}\",\"installed\":{}}}",
                        esc(&p.appid),
                        esc(&p.name),
                        esc(&p.engine),
                        esc(&p.graphics_api),
                        esc(&p.preferred_backend),
                        esc(&p.sync),
                        p.target_fps,
                        esc(&p.internal_res),
                        p.metalfx_scale,
                        p.direct_launch,
                        p.uncap_displaysync,
                        p.triple_buffer,
                        p.ignore_barriers,
                        esc(&p.status),
                        inst
                    );
                }
                println!("]");
                return Ok(());
            }
            if list.is_empty() {
                println!("No profiles found in {}", paths.profiles_dir.display());
            } else {
                println!(
                    "{:<10} {:<20} {:<16} {:<8} {:<6} {:<10} {}",
                    "APPID", "NAME", "ENGINE", "BACKEND", "FPS", "STATUS", "INSTALLED"
                );
                println!("{}", "-".repeat(86));
                for p in &list {
                    let inst = if p.game_dir(&paths.shared_steamapps).is_some() {
                        "yes"
                    } else {
                        "no"
                    };
                    println!(
                        "{:<10} {:<20} {:<16} {:<8} {:<6} {:<10} {}",
                        p.appid,
                        p.name,
                        p.engine,
                        p.preferred_backend,
                        p.target_fps,
                        p.status,
                        inst
                    );
                }
            }
            Ok(())
        }
        "profile" => {
            if args.len() < 3 {
                return Err(
                    "Usage: m4run profile <init|validate> [appid] [--name \"...\"] [--engine \"...\"] [--backend dxmt|metal4]"
                        .into(),
                );
            }
            match args[2].as_str() {
                "init" => {
                    if args.len() < 4 {
                        return Err("Usage: m4run profile init <appid> [--name \"...\"]".into());
                    }
                    let appid = &args[3];
                    let name = flag_val(args, "--name");
                    let engine = flag_val(args, "--engine");
                    let backend = flag_val(args, "--backend");
                    let path = scaffold_profile(
                        &paths.profiles_dir,
                        appid,
                        name.as_deref(),
                        engine.as_deref(),
                        backend.as_deref(),
                    )?;
                    println!("[OK] Created profile template -> {}", path.display());
                    Ok(())
                }
                "validate" => {
                    let targets = if args.len() >= 4 && !args[3].starts_with("--") {
                        vec![GameProfile::load_or_default(&paths.profiles_dir, &args[3])]
                    } else {
                        list_all_profiles(&paths.profiles_dir)
                    };
                    let mut total_errs = 0;
                    for p in &targets {
                        let errs = p.validate();
                        if errs.is_empty() {
                            println!(
                                "[OK] {} ({}) | backend={} | sync={} | {} @ {}fps",
                                p.appid,
                                p.name,
                                p.preferred_backend,
                                p.sync,
                                p.internal_res,
                                p.target_fps
                            );
                        } else {
                            total_errs += errs.len();
                            eprintln!("[FAIL] {} ({}):", p.appid, p.name);
                            for err in errs {
                                eprintln!("  - {}", err);
                            }
                        }
                    }
                    if total_errs > 0 {
                        Err(format!("{} validation error(s) found.", total_errs))
                    } else {
                        Ok(())
                    }
                }
                other => Err(format!("Unknown profile subcommand '{}'", other)),
            }
        }
        "run" => {
            if args.len() < 3 {
                Err("Usage: m4run run <appid> [--mode <raw|dxmt|tuned|metal4>]".into())
            } else {
                let appid = &args[2];
                let mode_opt = match flag_val(args, "--mode") {
                    Some(m) => Some(RunMode::from_str(&m)?),
                    None => None,
                };
                let metalfx = flag_val(args, "--metalfx").and_then(|s| s.parse::<f32>().ok());
                let res = flag_val(args, "--res");
                let direct = has_flag(args, "--direct");
                let via_steam = has_flag(args, "--steam");
                let keep_steam = has_flag(args, "--keep-steam");
                let hud = !has_flag(args, "--no-hud");
                let uncap = has_flag(args, "--uncap");
                let triple_buffer = has_flag(args, "--triple-buffer");
                let pace_fps = flag_val(args, "--pace").and_then(|s| s.parse::<u32>().ok());
                let ignore_barriers = has_flag(args, "--ignore-barriers");
                let low_fx = has_flag(args, "--low-fx");
                let max_fps = flag_val(args, "--max-fps").and_then(|s| s.parse::<u32>().ok());
                let gpu_guard_enabled = has_flag(args, "--gpu-guard");
                let force_dx12 = has_flag(args, "--dx12");
                let use_msync = has_flag(args, "--msync");
                let notes = flag_val(args, "--notes").unwrap_or_default();
                cmd_run(
                    &paths,
                    appid,
                    mode_opt,
                    metalfx,
                    res,
                    direct,
                    via_steam,
                    keep_steam,
                    hud,
                    uncap,
                    triple_buffer,
                    pace_fps,
                    ignore_barriers,
                    low_fx,
                    max_fps,
                    gpu_guard_enabled,
                    force_dx12,
                    use_msync,
                    notes,
                )
            }
        }
        "record" => {
            if args.len() < 3 {
                Err("Usage: m4run record <appid> --mode <raw|dxmt|tuned> --fps <avg> [--low <1pct>] [--gpu <pct>] [--notes \"...\"]".into())
            } else {
                let appid = &args[2];
                let mode = flag_val(args, "--mode").unwrap_or_else(|| "raw".into());
                let fps: f64 = flag_val(args, "--fps")
                    .and_then(|s| s.parse().ok())
                    .ok_or_else(|| "Provide --fps <number>".to_string())?;
                let low: f64 = flag_val(args, "--low")
                    .and_then(|s| s.parse().ok())
                    .unwrap_or(fps * 0.8);
                let gpu: f64 = flag_val(args, "--gpu")
                    .and_then(|s| s.parse().ok())
                    .unwrap_or(0.0);
                let notes = flag_val(args, "--notes").unwrap_or_default();
                let profile = GameProfile::load_or_default(&paths.profiles_dir, appid);
                record_manual_bench(
                    &paths.benchmarks_dir,
                    appid,
                    &profile.name,
                    &mode,
                    fps,
                    low,
                    gpu,
                    &notes,
                )
                .map(|p| println!("[OK] Recorded benchmark -> {}", p.display()))
            }
        }
        "compare" => {
            if args.len() < 3 {
                Err("Usage: m4run compare <appid> [--json]".into())
            } else {
                let as_json = has_flag(args, "--json");
                compare_benchmarks(&paths.benchmarks_dir, &args[2], as_json);
                Ok(())
            }
        }
        "kill" => {
            cmd_kill(&paths);
            Ok(())
        }
        other => Err(format!("Unknown command '{}'. Run `m4run --help`.", other)),
    }
}

fn main() {
    let args: Vec<String> = env::args().collect();
    if args.len() < 2 || has_flag(&args, "--help") || has_flag(&args, "-h") {
        print_help();
        return;
    }

    if let Err(e) = run_cli(&args) {
        eprintln!("[ERROR] {}", e);
        std::process::exit(1);
    }
}
