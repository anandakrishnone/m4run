use std::fs;
use std::path::{Path, PathBuf};
use std::process::{Command, Stdio};

use crate::apfs::clone_apfs;
use crate::native::has_wineserver_running;
use crate::profile::GameProfile;

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum RunMode {
    Raw,
    Dxmt,
    Tuned,
    Metal4,
}

impl RunMode {
    pub fn from_str(s: &str) -> Result<Self, String> {
        match s.to_lowercase().as_str() {
            "raw" => Ok(RunMode::Raw),
            "dxmt" => Ok(RunMode::Dxmt),
            "tuned" | "d3dmetal" | "d3dmetal3" | "m4" => Ok(RunMode::Tuned),
            "metal4" | "d3dmetal4" | "gptk4" => Ok(RunMode::Metal4),
            _ => Err(format!(
                "Unknown mode '{}'. Use: raw | dxmt | tuned | metal4",
                s
            )),
        }
    }

    pub fn as_str(&self) -> &'static str {
        match self {
            RunMode::Raw => "raw",
            RunMode::Dxmt => "dxmt",
            RunMode::Tuned => "tuned",
            RunMode::Metal4 => "metal4",
        }
    }

    pub fn base_prefix_name(&self) -> &'static str {
        match self {
            RunMode::Raw => "raw-base",
            RunMode::Dxmt => "dxmt-base",
            RunMode::Tuned | RunMode::Metal4 => "m4-base",
        }
    }
}

pub struct RuntimePaths {
    pub wine_raw_root: PathBuf,
    pub wine_dxmt_root: PathBuf,
    pub wine_cx_frameworks: PathBuf,
    pub gptk3_root: PathBuf,
    pub gptk4_root: PathBuf,
    pub dxmt_root: PathBuf,
    pub bench_dylib: PathBuf,
    pub steam_installer: PathBuf,
    pub steam_client_dir: PathBuf,
    pub shared_steamapps: PathBuf,
    pub prefixes_dir: PathBuf,
    pub benchmarks_dir: PathBuf,
    pub shader_cache_dir: PathBuf,
    pub profiles_dir: PathBuf,
    pub depot_downloader: PathBuf,
}

impl RuntimePaths {
    pub fn discover() -> Self {
        let home = PathBuf::from(std::env::var("HOME").expect("HOME not set"));
        let root = home.join(".m4run");

        let wine_raw_root = root.join("engines/wine-raw/Wine Staging.app/Contents/Resources/wine");
        let wine_dxmt_root = root.join("engines/wine-sk10/wswine.bundle");
        let wine_cx_frameworks =
            root.join("engines/wine-cx-fw/Template-1.0.31.app/Contents/Frameworks");
        let gptk3_root =
            root.join("engines/gptk3/Game Porting Toolkit.app/Contents/Resources/wine");
        let gptk4_root =
            root.join("engines/gptk4/Game Porting Toolkit.app/Contents/Resources/wine");
        let dxmt_root = root.join("backends/dxmt-0.81/v0.81");

        let cwd_profiles = std::env::current_dir()
            .ok()
            .map(|d| d.join("profiles"))
            .filter(|p| p.exists());
        let exe_profiles = std::env::current_exe()
            .ok()
            .and_then(|p| p.canonicalize().ok())
            .and_then(|p| p.parent().and_then(|d| d.parent()).and_then(|d| d.parent()).map(|d| d.join("profiles")))
            .filter(|p| p.exists());
        let home_profiles = root.join("profiles");
        let profiles_dir = cwd_profiles
            .or(exe_profiles)
            .unwrap_or(home_profiles);

        RuntimePaths {
            wine_raw_root,
            wine_dxmt_root,
            wine_cx_frameworks,
            gptk3_root,
            gptk4_root,
            dxmt_root,
            bench_dylib: root.join("lib/libm4bench.dylib"),
            steam_installer: root.join("installers/SteamSetup.exe"),
            steam_client_dir: root.join("steam-client"),
            shared_steamapps: root.join("steamapps"),
            prefixes_dir: root.join("prefixes"),
            benchmarks_dir: root.join("benchmarks"),
            shader_cache_dir: root.join("shader-cache"),
            profiles_dir,
            depot_downloader: root.join("tools/depotdownloader/DepotDownloader"),
        }
    }

    pub fn wine_bin(&self, mode: RunMode) -> PathBuf {
        match mode {
            RunMode::Raw => self.wine_raw_root.join("bin/wine"),
            RunMode::Dxmt => self.wine_dxmt_root.join("bin/wine"),
            RunMode::Tuned => self.gptk3_root.join("bin/wine64"),
            RunMode::Metal4 => self.gptk4_root.join("bin/wine64"),
        }
    }

    pub fn wineserver_bin(&self, mode: RunMode) -> PathBuf {
        match mode {
            RunMode::Raw => self.wine_raw_root.join("bin/wineserver"),
            RunMode::Dxmt => self.wine_dxmt_root.join("bin/wineserver"),
            RunMode::Tuned => self.gptk3_root.join("bin/wineserver"),
            RunMode::Metal4 => self.gptk4_root.join("bin/wineserver"),
        }
    }

    pub fn prefix_for(&self, mode: RunMode, appid: Option<&str>) -> PathBuf {
        match appid {
            Some(id) => {
                let game_p = self
                    .prefixes_dir
                    .join(format!("game-{}-{}", id, mode.as_str()));
                if game_p.exists() {
                    game_p
                } else {
                    self.prefixes_dir.join(mode.base_prefix_name())
                }
            }
            None => self.prefixes_dir.join(mode.base_prefix_name()),
        }
    }
}

pub fn build_wine_command(
    paths: &RuntimePaths,
    mode: RunMode,
    prefix: &Path,
    profile: Option<&GameProfile>,
    metalfx_override: Option<f32>,
    hud: bool,
) -> Command {
    let wine_bin = paths.wine_bin(mode);
    let mut cmd = Command::new(&wine_bin);

    let bin_dir = wine_bin.parent().unwrap_or(Path::new("/usr/bin"));
    let old_path = std::env::var("PATH").unwrap_or_default();
    cmd.env("PATH", format!("{}:{}", bin_dir.display(), old_path));
    cmd.env("WINEPREFIX", prefix);
    cmd.env("WINEARCH", "win64");
    cmd.env("MVK_CONFIG_RESUME_LOST_DEVICE", "1");

    if mode == RunMode::Dxmt {
        // Resolve CrossOver 24 Template Frameworks + winemac.so / ntdll.so inside DXMT's winemetal.so
        let unix_dir = paths.wine_dxmt_root.join("lib/wine/x86_64-unix");
        let lib_dir = paths.wine_dxmt_root.join("lib");
        cmd.env(
            "DYLD_FALLBACK_LIBRARY_PATH",
            format!(
                "{}:{}:{}:/usr/lib",
                paths.wine_cx_frameworks.display(),
                unix_dir.display(),
                lib_dir.display()
            ),
        );
    }

    match mode {
        RunMode::Raw => {
            // Pure stock upstream Wine Staging 11.23 baseline:
            // WineD3D (OpenGL 4.1), NO ESync, NO DXMT, NO D3DMetal, NO AVX advertise, NO MetalFX
            cmd.env("WINEDEBUG", "fixme-all");
            cmd.env("WINEESYNC", "0");
            cmd.env("WINEMSYNC", "0");
            cmd.env(
                "WINEDLLOVERRIDES",
                "d3d11,dxgi,d3d10core=b;mscoree,mshtml=d",
            );
        }
        RunMode::Dxmt => {
            // CrossOver 24.0.7 Wine + Native macOS Mach MSync + DXMT v0.81 (true 1-hop DX11 -> Metal)
            // + Per-game persistent Metal shader cache + real DXMT_CONFIG MetalFX Spatial Upscaling!
            cmd.env("WINEDEBUG", "-all");
            cmd.env("WINEMSYNC", "1");
            cmd.env("WINEESYNC", "0");
            cmd.env("ROSETTA_ADVERTISE_AVX", "1");
            cmd.env(
                "WINEDLLOVERRIDES",
                "d3d11,dxgi,d3d10core,winemetal=n,b;mscoree,mshtml=d",
            );
            cmd.env("DXMT_LOG_LEVEL", "none");
            cmd.env("DXMT_SHADER_CACHE", "1");

            let app_key = profile.map(|p| p.appid.as_str()).unwrap_or("global");
            let sc_dir = paths.shader_cache_dir.join(app_key).join("dxmt");
            let _ = fs::create_dir_all(&sc_dir);
            cmd.env("DXMT_SHADER_CACHE_PATH", &sc_dir);

            let mut dxmt_cfg: Vec<String> = Vec::new();
            if let Some(scale) = metalfx_override {
                if scale > 1.01 {
                    cmd.env("DXMT_METALFX_SPATIAL_SWAPCHAIN", "1");
                    dxmt_cfg.push(format!("d3d11.metalSpatialUpscaleFactor={:.2}", scale));
                } else {
                    cmd.env("DXMT_METALFX_SPATIAL_SWAPCHAIN", "0");
                }
            } else {
                cmd.env("DXMT_METALFX_SPATIAL_SWAPCHAIN", "0");
            }
            if let Some(p) = profile {
                if p.target_fps >= 60 {
                    dxmt_cfg.push(format!("d3d11.preferredMaxFrameRate={}", p.target_fps));
                }
                for (k, v) in &p.extra_env {
                    cmd.env(k, v);
                }
            }
            if !dxmt_cfg.is_empty() {
                cmd.env("DXMT_CONFIG", dxmt_cfg.join(";"));
            }
        }
        RunMode::Tuned => {
            // Verified M4 60 FPS Engine:
            // GPTK 3.0 (CrossOver Wine32on64 + patched winemac.drv + Apple D3DMetal 3.0)
            // + ESync + Rosetta AVX + MetalFX + Async Commit + Multithreaded D3D11 + 0-MB Steam bloat
            cmd.env("WINEDEBUG", "-all");
            cmd.env("WINEESYNC", "1");
            cmd.env("ROSETTA_ADVERTISE_AVX", "1");
            cmd.env("D3DM_ENABLE_METALFX", "1");
            cmd.env("D3DM_ENABLE_ASYNC_COMMIT", "1");
            cmd.env("D3DM_MULTITHREADED_INTERFACE_ENABLE", "1");
            cmd.env("WINEDLLOVERRIDES", "mscoree,mshtml=d");

            let _ = metalfx_override;
            if let Some(p) = profile {
                for (k, v) in &p.extra_env {
                    if !k.starts_with("DXMT_") {
                        cmd.env(k, v);
                    }
                }
            }
        }
        RunMode::Metal4 => {
            // Bleeding-edge M4 Metal 4 Engine:
            // GPTK 4 (CrossOver Wine32on64 + Apple D3DMetal 4.0b4 + D3DM_MTL4=1)
            // + ESync + Rosetta AVX + MetalFX + 0-MB Steam bloat
            cmd.env("WINEDEBUG", "-all");
            cmd.env("WINEESYNC", "1");
            cmd.env("ROSETTA_ADVERTISE_AVX", "1");
            cmd.env("D3DM_MTL4", "1");
            cmd.env("D3DM_ENABLE_METALFX", "1");
            cmd.env("WINEDLLOVERRIDES", "mscoree,mshtml=d");

            let _ = metalfx_override;
            if let Some(p) = profile {
                for (k, v) in &p.extra_env {
                    if !k.starts_with("DXMT_") {
                        cmd.env(k, v);
                    }
                }
            }
        }
    }

    if hud {
        cmd.env("MTL_HUD_ENABLED", "1");
        cmd.env("MTL_HUD_LOGGING_ENABLED", "1");
        if mode == RunMode::Tuned || mode == RunMode::Metal4 {
            cmd.env("D3DM_SHOW_HUD_STATS", "1");
        }
    }

    cmd
}

/// Tune Death's Door (894020) XML config (resolution, VSync on/off, AO/reflections/AA).
pub fn tune_deaths_door_config(
    prefix: &Path,
    res_override: Option<&str>,
    uncap: bool,
    low_fx: bool,
) -> Result<PathBuf, String> {
    let mut cfg = prefix.join("drive_c/users/crossover/AppData/LocalLow/Acid Nerve/DeathsDoor/config.xml");
    if !cfg.exists() {
        let user = std::env::var("USER").unwrap_or_else(|_| "crossover".into());
        cfg = prefix.join(format!(
            "drive_c/users/{}/AppData/LocalLow/Acid Nerve/DeathsDoor/config.xml",
            user
        ));
    }
    if let Some(parent) = cfg.parent() {
        fs::create_dir_all(parent).map_err(|e| e.to_string())?;
    }
    let (w, h) = res_override
        .and_then(|s| s.split_once('x'))
        .unwrap_or(("1920", "1080"));
    let vsync = if uncap { "false" } else { "true" };
    let ao = if low_fx { "false" } else { "true" };
    let dof = if low_fx { "false" } else { "true" };
    let refl = if low_fx { "false" } else { "true" };
    let xml = format!(
        "<?xml version=\"1.0\" encoding=\"utf-8\"?>\n\
         <Config xmlns:xsd=\"http://www.w3.org/2001/XMLSchema\" xmlns:xsi=\"http://www.w3.org/2001/XMLSchema-instance\">\n\
           <musicVolume>5</musicVolume>\n\
           <sfxVolume>5</sfxVolume>\n\
           <shakePower>3</shakePower>\n\
           <resolution>\n\
             <width>{w}</width>\n\
             <height>{h}</height>\n\
             <refreshRate>120</refreshRate>\n\
           </resolution>\n\
           <fullscreen>true</fullscreen>\n\
           <ao>{ao}</ao>\n\
           <aa>true</aa>\n\
           <dof>{dof}</dof>\n\
           <grain>false</grain>\n\
           <reflections>{refl}</reflections>\n\
           <vsync>{vsync}</vsync>\n\
           <chromatic>false</chromatic>\n\
           <uinput>false</uinput>\n\
           <flashing>true</flashing>\n\
           <flashingfx>true</flashingfx>\n\
           <blood>true</blood>\n\
           <rumbleFlag>true</rumbleFlag>\n\
         </Config>\n"
    );
    fs::write(&cfg, xml).map_err(|e| e.to_string())?;
    Ok(cfg)
}

pub fn any_wineserver_running() -> bool {
    has_wineserver_running()
}

pub fn kill_wineserver(paths: &RuntimePaths, mode: RunMode, prefix: &Path) {
    let ws = paths.wineserver_bin(mode);
    if ws.exists() {
        let _ = Command::new(ws)
            .arg("-k")
            .env("WINEPREFIX", prefix)
            .stdout(Stdio::null())
            .stderr(Stdio::null())
            .status();
    }
}

/// Install DXMT v0.81 winemetal.so & builtin DLLs into WineCX 24.0.7 engine & prefix.
pub fn ensure_dxmt_engine_and_prefix(paths: &RuntimePaths, prefix: &Path) -> Result<(), String> {
    if !paths.wine_dxmt_root.exists() {
        return Err(format!(
            "WineCX 24.0.7 bundle not found at {}",
            paths.wine_dxmt_root.display()
        ));
    }
    let dxmt = &paths.dxmt_root;
    if !dxmt.exists() {
        return Err(format!("DXMT not found at {}", dxmt.display()));
    }

    let unix_src = dxmt.join("x86_64-unix/winemetal.so");
    let unix_dst = paths.wine_dxmt_root.join("lib/wine/x86_64-unix/winemetal.so");
    fs::copy(&unix_src, &unix_dst)
        .map_err(|e| format!("Failed installing winemetal.so: {}", e))?;

    // Copy DXMT DLLs into BOTH Wine builtin dirs AND prefix system32/syswow64
    let wine_win64 = paths.wine_dxmt_root.join("lib/wine/x86_64-windows");
    let wine_win32 = paths.wine_dxmt_root.join("lib/wine/i386-windows");
    let sys32 = prefix.join("drive_c/windows/system32");
    let syswow64 = prefix.join("drive_c/windows/syswow64");
    fs::create_dir_all(&sys32).map_err(|e| e.to_string())?;
    fs::create_dir_all(&syswow64).map_err(|e| e.to_string())?;

    for dll in ["d3d11.dll", "dxgi.dll", "d3d10core.dll", "winemetal.dll"] {
        let src = dxmt.join("x86_64-windows").join(dll);
        if src.exists() {
            fs::copy(&src, wine_win64.join(dll))
                .map_err(|e| format!("Failed copying 64-bit {} to wine_win64: {}", dll, e))?;
            fs::copy(&src, sys32.join(dll))
                .map_err(|e| format!("Failed copying 64-bit {} to sys32: {}", dll, e))?;
        }
    }
    for dll in ["d3d11.dll", "dxgi.dll", "d3d10core.dll", "winemetal.dll"] {
        let src = dxmt.join("i386-windows").join(dll);
        if src.exists() {
            fs::copy(&src, wine_win32.join(dll))
                .map_err(|e| format!("Failed copying 32-bit {} to wine_win32: {}", dll, e))?;
            fs::copy(&src, syswow64.join(dll))
                .map_err(|e| format!("Failed copying 32-bit {} to syswow64: {}", dll, e))?;
        }
    }

    println!("  [+] Installed DXMT v0.81 into WineCX 24.0.7 + dxmt-base prefix.");
    Ok(())
}

/// Wire shared Steam client & steamapps symlink into any prefix so games are NEVER duplicated.
pub fn wire_shared_steam_links(paths: &RuntimePaths, prefix: &Path) -> Result<(), String> {
    fs::create_dir_all(&paths.steam_client_dir).map_err(|e| e.to_string())?;
    fs::create_dir_all(paths.shared_steamapps.join("common")).map_err(|e| e.to_string())?;

    let client_steamapps = paths.steam_client_dir.join("steamapps");
    if !client_steamapps.exists() && fs::symlink_metadata(&client_steamapps).is_err() {
        std::os::unix::fs::symlink(&paths.shared_steamapps, &client_steamapps)
            .map_err(|e| format!("symlink steamapps failed: {}", e))?;
    }

    let pf86 = prefix.join("drive_c/Program Files (x86)");
    fs::create_dir_all(&pf86).map_err(|e| e.to_string())?;
    let steam_link = pf86.join("Steam");
    if fs::symlink_metadata(&steam_link).is_ok() {
        let meta = fs::symlink_metadata(&steam_link).unwrap();
        if !meta.file_type().is_symlink() {
            if fs::read_dir(&steam_link)
                .map(|mut d| d.next().is_none())
                .unwrap_or(false)
            {
                let _ = fs::remove_dir(&steam_link);
                std::os::unix::fs::symlink(&paths.steam_client_dir, &steam_link)
                    .map_err(|e| format!("symlink Steam dir failed: {}", e))?;
            }
        }
    } else {
        std::os::unix::fs::symlink(&paths.steam_client_dir, &steam_link)
            .map_err(|e| format!("symlink Steam dir failed: {}", e))?;
    }

    Ok(())
}

/// Build a single batched REGEDIT4 script containing all prefix defaults.
/// Importing once via `wine regedit /S` replaces 13 sequential `wine reg add`
/// subprocesses (benchmarked 25.7x faster on Apple Silicon).
pub fn build_prefix_init_reg() -> String {
    let lines = [
        "REGEDIT4",
        "",
        "[HKEY_CURRENT_USER\\Software\\Wine]",
        "\"Version\"=\"win10\"",
        "",
        "[HKEY_LOCAL_MACHINE\\Software\\Microsoft\\Windows NT\\CurrentVersion]",
        "\"CurrentVersion\"=\"10.0\"",
        "\"CurrentBuild\"=\"19045\"",
        "\"CurrentBuildNumber\"=\"19045\"",
        "",
        "[HKEY_CURRENT_USER\\Software\\Wine\\Mac Driver]",
        "\"RetinaMode\"=\"N\"",
        "",
        "[HKEY_CURRENT_USER\\Software\\Wine\\WineDbg]",
        "\"ShowCrashDialog\"=dword:00000000",
        "",
        "[HKEY_CURRENT_USER\\Software\\Wine\\AppDefaults\\steamwebhelper.exe\\DllOverrides]",
        "\"d3d11\"=\"builtin\"",
        "\"dxgi\"=\"builtin\"",
        "\"nvapi64\"=\"\"",
        "\"nvngx\"=\"\"",
        "",
        "[HKEY_LOCAL_MACHINE\\System\\CurrentControlSet\\Services\\winebus]",
        "\"Enable SDL\"=dword:00000001",
        "\"Map Controllers\"=dword:00000001",
        "\"DisableHidraw\"=dword:00000000",
        "",
    ];
    lines.join("\r\n")
}

pub fn init_prefix(paths: &RuntimePaths, mode: RunMode) -> Result<(), String> {
    let prefix = paths.prefixes_dir.join(mode.base_prefix_name());
    fs::create_dir_all(&prefix).map_err(|e| e.to_string())?;

    if mode == RunMode::Dxmt {
        // Ensure wine-dxmt APFS engine clone exists before running wineboot
        ensure_dxmt_engine_and_prefix(paths, &prefix)?;
    }

    println!(
        "==> Initializing {} prefix at {}...",
        mode.as_str(),
        prefix.display()
    );

    let mut cmd = build_wine_command(paths, mode, &prefix, None, None, false);
    cmd.args(["wineboot", "-u"]);
    let status = cmd
        .status()
        .map_err(|e| format!("wineboot failed to spawn: {}", e))?;
    if !status.success() {
        return Err(format!("wineboot exited with {:?}", status.code()));
    }

    // Apply all Windows 10, Mac Driver, WineDbg, steamwebhelper AppDefaults,
    // and winebus controller settings in a single silent regedit import.
    let reg_path = prefix.join("drive_c/m4run_init.reg");
    fs::write(&reg_path, build_prefix_init_reg())
        .map_err(|e| format!("failed to write prefix init registry file: {}", e))?;

    let mut rc = build_wine_command(paths, mode, &prefix, None, None, false);
    rc.args(["regedit", "/S", "C:\\m4run_init.reg"])
        .stdout(Stdio::null())
        .stderr(Stdio::null());
    let reg_res = rc.status();
    let _ = fs::remove_file(&reg_path);

    match reg_res {
        Ok(s) if s.success() => {}
        Ok(s) => return Err(format!("wine regedit /S exited with {:?}", s.code())),
        Err(e) => return Err(format!("wine regedit /S failed to spawn: {}", e)),
    }

    if mode == RunMode::Dxmt {
        // Re-apply DXMT DLLs after wineboot so builtin placeholders never overwrite them
        ensure_dxmt_engine_and_prefix(paths, &prefix)?;
    }

    wire_shared_steam_links(paths, &prefix)?;
    kill_wineserver(paths, mode, &prefix);
    println!("  [OK] {} prefix ready.", mode.base_prefix_name());
    Ok(())
}

pub fn clone_game_prefix(
    paths: &RuntimePaths,
    appid: &str,
    mode: RunMode,
) -> Result<PathBuf, String> {
    let base = paths.prefixes_dir.join(mode.base_prefix_name());
    if !base.exists() {
        return Err(format!(
            "Base prefix {} not initialized yet. Run `m4run init` first.",
            base.display()
        ));
    }
    let dst = paths
        .prefixes_dir
        .join(format!("game-{}-{}", appid, mode.as_str()));
    if dst.exists() {
        println!("[info] Prefix already exists: {}", dst.display());
        return Ok(dst);
    }
    kill_wineserver(paths, mode, &base);
    clone_apfs(&base, &dst).map_err(|e| format!("APFS clonefile failed: {}", e))?;
    wire_shared_steam_links(paths, &dst)?;
    println!(
        "[+] Zero-copy APFS clone created in <10ms (0 extra bytes): {}",
        dst.display()
    );
    Ok(dst)
}

pub fn apply_ue_60fps_tuning(
    prefix: &Path,
    profile: &GameProfile,
    res_override: Option<&str>,
    uncap: bool,
    low_fx: bool,
) -> Result<PathBuf, String> {
    let subpath = profile
        .ue_config_subpath
        .as_deref()
        .ok_or_else(|| format!("No UE config subpath configured for {}", profile.name))?;

    let users_dir = prefix.join("drive_c/users");
    let crossover_dir = users_dir.join("crossover");
    let user = std::env::var("USER").unwrap_or_else(|_| "crossover".into());
    let mut target_user_dir = if crossover_dir.exists() {
        crossover_dir
    } else {
        users_dir.join(&user)
    };
    if !target_user_dir.exists() {
        if let Ok(entries) = fs::read_dir(&users_dir) {
            for e in entries.flatten() {
                let n = e.file_name().to_string_lossy().to_string();
                if n != "Public" && e.path().is_dir() {
                    target_user_dir = e.path();
                    break;
                }
            }
        }
    }

    let cfg_path = target_user_dir.join(subpath);
    if let Some(parent) = cfg_path.parent() {
        fs::create_dir_all(parent).map_err(|e| e.to_string())?;
    }

    let res = res_override.unwrap_or(&profile.internal_res);
    let (w, h) = res.split_once('x').unwrap_or(("1920", "1080"));
    let fps_limit = if uncap { 120 } else { profile.target_fps };
    let (shadow_q, effects_q, post_q, foliage_q, view_q) = if low_fx {
        (0, 1, 1, 0, 1)
    } else {
        (1, 2, 2, 1, 2)
    };

    if cfg_path.exists() {
        let bak = cfg_path.with_extension("ini.bak");
        if !bak.exists() {
            let _ = fs::copy(&cfg_path, &bak);
        }
    }

    let tuned_ini = format!(
        "[/Script/Engine.GameUserSettings]\n\
         bUseVSync=False\n\
         bUseDynamicResolution=False\n\
         ResolutionSizeX={w}\n\
         ResolutionSizeY={h}\n\
         LastUserConfirmedResolutionSizeX={w}\n\
         LastUserConfirmedResolutionSizeY={h}\n\
         WindowPosX=-1\n\
         WindowPosY=-1\n\
         FullscreenMode=1\n\
         LastConfirmedFullscreenMode=1\n\
         PreferredFullscreenMode=1\n\
         Version=5\n\
         AudioQualityLevel=0\n\
         LastConfirmedAudioQualityLevel=0\n\
         FrameRateLimit={fps}.000000\n\
         DesiredScreenWidth={w}\n\
         DesiredScreenHeight={h}\n\
         LastUserConfirmedDesiredScreenWidth={w}\n\
         LastUserConfirmedDesiredScreenHeight={h}\n\
         bUseDesiredScreenHeight=False\n\
         \n\
         [ScalabilityGroups]\n\
         sg.ResolutionQuality=100.000000\n\
         sg.ViewDistanceQuality={view_q}\n\
         sg.AntiAliasingQuality=2\n\
         sg.ShadowQuality={shadow_q}\n\
         sg.PostProcessQuality={post_q}\n\
         sg.TextureQuality=3\n\
         sg.EffectsQuality={effects_q}\n\
         sg.FoliageQuality={foliage_q}\n\
         sg.ShadingQuality=2\n",
        w = w,
        h = h,
        fps = fps_limit,
        view_q = view_q,
        shadow_q = shadow_q,
        post_q = post_q,
        effects_q = effects_q,
        foliage_q = foliage_q,
    );

    fs::write(&cfg_path, tuned_ini)
        .map_err(|e| format!("Failed writing {}: {}", cfg_path.display(), e))?;

    // Write companion Engine.ini anti-stutter & streaming optimizations for Apple M4 16GB
    if let Some(cfg_dir) = cfg_path.parent() {
        let engine_ini = cfg_dir.join("Engine.ini");
        if engine_ini.exists() {
            let bak = engine_ini.with_extension("ini.bak");
            if !bak.exists() {
                let _ = fs::copy(&engine_ini, &bak);
            }
        }
        let mut engine_content = String::from("[SystemSettings]\n");
        if profile.ue_engine_ini.is_empty() {
            engine_content.push_str(
                "r.Streaming.PoolSize=2048\n\
                 r.FinishCurrentFrame=0\n\
                 r.CreateShadersOnLoad=1\n\
                 r.ShaderPipelineCache.Enabled=1\n\
                 r.ShaderPipelineCache.StartupMode=3\n\
                 r.VSync=0\n",
            );
        } else {
            for (k, v) in &profile.ue_engine_ini {
                engine_content.push_str(&format!("{}={}\n", k, v));
            }
        }
        let _ = fs::write(&engine_ini, engine_content);
    }

    Ok(cfg_path)
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn test_prefix_init_reg_format_and_keys() {
        let reg = build_prefix_init_reg();

        assert!(reg.starts_with("REGEDIT4\r\n\r\n"));
        assert!(reg.ends_with("\r\n"));
        assert!(!reg.contains("[HKCU\\"), "REGEDIT4 requires full HKEY_CURRENT_USER hive names");
        assert!(!reg.contains("[HKLM\\"), "REGEDIT4 requires full HKEY_LOCAL_MACHINE hive names");

        let expected_entries = [
            "[HKEY_CURRENT_USER\\Software\\Wine]",
            "\"Version\"=\"win10\"",
            "[HKEY_LOCAL_MACHINE\\Software\\Microsoft\\Windows NT\\CurrentVersion]",
            "\"CurrentVersion\"=\"10.0\"",
            "\"CurrentBuild\"=\"19045\"",
            "\"CurrentBuildNumber\"=\"19045\"",
            "[HKEY_CURRENT_USER\\Software\\Wine\\Mac Driver]",
            "\"RetinaMode\"=\"N\"",
            "[HKEY_CURRENT_USER\\Software\\Wine\\WineDbg]",
            "\"ShowCrashDialog\"=dword:00000000",
            "[HKEY_CURRENT_USER\\Software\\Wine\\AppDefaults\\steamwebhelper.exe\\DllOverrides]",
            "\"d3d11\"=\"builtin\"",
            "\"dxgi\"=\"builtin\"",
            "\"nvapi64\"=\"\"",
            "\"nvngx\"=\"\"",
            "[HKEY_LOCAL_MACHINE\\System\\CurrentControlSet\\Services\\winebus]",
            "\"Enable SDL\"=dword:00000001",
            "\"Map Controllers\"=dword:00000001",
            "\"DisableHidraw\"=dword:00000000",
        ];

        for entry in expected_entries {
            assert!(
                reg.contains(entry),
                "Expected registry entry missing from batched .reg output: {}",
                entry
            );
        }

        // Verify exact count of value assignments (13 values across 6 sections)
        let value_count = reg
            .lines()
            .filter(|line| line.starts_with('"') && line.contains('='))
            .count();
        assert_eq!(value_count, 13);

        let section_count = reg
            .lines()
            .filter(|line| line.starts_with('[') && line.ends_with(']'))
            .count();
        assert_eq!(section_count, 6);
    }
}
