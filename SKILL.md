---
name: m4run-game-compatibility
description: >-
  Add, validate, benchmark, and tune Windows Steam games for locked 60 FPS on
  Apple Silicon macOS using m4run. Use when a user asks an AI agent to add a new
  game profile, diagnose low FPS or stutter, race DXMT vs D3DMetal 4, or tune
  Unreal Engine / Unity configs inside m4run.
---

# m4run Agent Compatibility & Tuning Playbook

Follow this exact procedure whenever adding support for a new Steam game or tuning an existing game in `m4run`.

## 1. Ground Rules

- Never fabricate FPS numbers, resolutions, or compatibility claims. Every `status = "verified"` profile must be backed by real `m4run compare <appid> --json` output recorded on Apple Silicon hardware.
- Never hardcode personal usernames, Steam passwords, or absolute home paths (`/Users/<name>/...`) inside `profiles/*.toml`.
- Prefer 1-hop Metal backends (`dxmt` for DX11 with Mach `MSync`, `metal4` for DX12 with `D3DM_MTL4=1`). Never route DX11 through Vulkan/MoltenVK when DXMT or D3DMetal works.
- Always run benchmarks with `--gpu-guard` so background Chromium/Electron GPU helpers cannot skew M4 GPU utilization.

## 2. Step-by-Step Procedure to Add a New Game

### Step 1: Identify AppID, Engine, and API
Determine from SteamDB, PCGamingWiki, or the downloaded game folder (`~/.m4run/steamapps/common/<InstallDir>`):
1. Numeric Steam AppID (`<appid>`).
2. Engine: Unreal Engine 4, Unreal Engine 5, Unity, RE Engine, Source, or custom.
3. Graphics API: `DX11`, `DX12`, or dual (`-dx11` / `-dx12` flag support).
4. Executable relative path (`exe_rel_path`) and whether the game boots cleanly via `--direct` (DRM-free / offline-capable) or requires Steamworks IPC (`--steam`).
5. Anti-cheat check: if the game uses kernel anti-cheat (EAC kernel mode, Vanguard, BattlEye kernel mode, Ricochet), stop immediately and report it as unsupported on macOS.

### Step 2: Scaffold & Populate `profiles/<appid>.toml`
Run:
```bash
m4run profile init <appid> --name "<Game Name>" --engine "<Engine>" --backend <dxmt|metal4>
```
Choose the initial backend using this heuristic:
- **DX11-only games (Unity, UE4 DX11, older AAA):** Start with `preferred_backend = "dxmt"`, `sync = "msync"`. DXMT translates D3D11 directly to Metal in 1 hop and supports built-in MetalFX Spatial Upscaling (`metalfx_scale = 1.3` to `1.5`).
- **DX12 games (UE4 with `-dx12`, UE5, modern AAA):** Start with `preferred_backend = "metal4"`, `sync = "esync"`, `launch_args = ["-dx12"]`.

Fill in `install_dir_name`, `exe_rel_path`, `direct_launch`, and engine config paths:
- **Unreal Engine 4/5:** Set `config_preset = "ue4"` and `ue_config_subpath = "AppData/Local/<ProjectName>/Saved/Config/WindowsNoEditor/GameUserSettings.ini"` (or `Windows/` for UE5). Add anti-stutter CVars under `[ue_engine_ini]`:
  ```toml
  [ue_engine_ini]
  r.Streaming.PoolSize = "2048"
  r.FinishCurrentFrame = "0"
  r.CreateShadersOnLoad = "1"
  r.ShaderPipelineCache.Enabled = "1"
  r.ShaderPipelineCache.StartupMode = "3"
  r.VSync = "0"
  ```
- **Unity:** Set `config_preset = "unity_xml"` or `none`, disable in-game VSync so `m4bench.dylib` handles pacing without 30 FPS cliffs.

Validate immediately:
```bash
m4run profile validate <appid>
```

### Step 3: Run Controlled Head-to-Head Benchmarks
Download the game natively (if not already present):
```bash
m4run download <appid> --qr
```

Run controlled 20 to 30 second gameplay passes in the exact same scene:
```bash
# Candidate A: 1-hop DX11 -> Metal (WineCX 24.0.7 + Mach MSync + DXMT v0.81)
m4run run <appid> --mode dxmt --gpu-guard --uncap --res 1920x1080 --notes "DXMT 0.81 + MSync | 1080p"

# Candidate B: 1-hop DX12 -> Metal 4 (GPTK 4 + D3DMetal 4 + D3DM_MTL4=1)
m4run run <appid> --mode metal4 --dx12 --gpu-guard --uncap --res 1920x1080 --notes "D3DMetal 4 + -dx12 | 1080p"
```

Inspect structured telemetry:
```bash
m4run compare <appid> --json
```

### Step 4: Diagnose Bottlenecks Using Telemetry
Read the JSON fields (`avg_fps`, `low_1pct_fps`, `p95_ft_ms`, `stutter_frames`, `avg_gpu_pct`, `avg_wine_cpu_pct`, `peak_wine_rss_mb`) and apply the matching fix:

| Symptom | Root Cause | Action |
| :--- | :--- | :--- |
| `avg_gpu_pct >= 92` and `avg_fps < 60` | GPU-bound | Enable `--metalfx 1.4` or `1.5` (DXMT), lower `internal_res` (e.g. `1600x900`), or add `--low-fx`. |
| `avg_gpu_pct < 80` and `avg_wine_cpu_pct >= 260` | CPU or sync-bound | Switch to `--mode dxmt` (Mach `MSync`) for DX11, or test `--mode metal4 --dx12` / `--ignore-barriers`. |
| `p50_ft_ms ~ 16.7` and `p95_ft_ms ~ 33.3` | macOS VSync 30 FPS cliff | Set `uncap_displaysync = true`, `triple_buffer = true`, and `--pace 60` (or `--max-fps 60` on Metal 4). |
| `stutter_frames` high on first run only | Shader PSO compilation | Re-run the exact same route once to warm DXMT/Metal shader cache; keep `r.CreateShadersOnLoad = "1"` for UE. |
| `peak_wine_rss_mb > 9500` on 16 GB Mac | Unified memory pressure | Ensure `direct_launch = true` (0 MB Steam Chromium), enable `--gpu-guard`, cap `r.Streaming.PoolSize = "1536"`. |
| Direct launch exits immediately or loops on launcher | Steamworks DRM / online co-op | Set `direct_launch = false` and test with `--steam` and Steam Overlay disabled. |

### Step 5: Lock Verified Profile & Verify Tests
Once the game achieves **Avg >= 58 FPS** and **p95 <= 20 ms** (or the highest stable target for the chip):
1. Write the winning `preferred_backend`, `sync`, `internal_res`, `metalfx_scale`, `launch_args`, and `status = "verified"` into `profiles/<appid>.toml`.
2. Run `m4run profile validate` and `cargo test`.
3. Include the exact `m4run compare <appid>` output and Mac hardware spec (chip, RAM, macOS version) in the pull request.

## 3. Environment Reference (Injected by `m4run`)

- `M4BENCH_FRAMES_CSV`: Output CSV path for nanosecond `CAMetalLayer nextDrawable` frame timing.
- `M4BENCH_NO_DISPLAYSYNC=1`: Forces `layer.displaySyncEnabled = NO` to eliminate 30 FPS double-interval drops.
- `M4BENCH_TRIPLE_BUFFER=1`: Sets `layer.maximumDrawableCount = 3`.
- `M4BENCH_TARGET_FPS=<N>`: Enables hybrid sleep/yield microsecond frame pacer inside `libm4bench.dylib` (works on both DXMT and D3DMetal).
- `M4BENCH_PCORE_BOOST=1`: Pins the Metal render thread to Apple Silicon Performance cores (`QOS_CLASS_USER_INTERACTIVE`).
- `WINEMSYNC=1`: Native macOS Mach `ulock` synchronization (WineCX 24.0.7).
- `D3DM_MTL4=1`, `D3DM_MAX_FPS=<N>`, `D3DM_IGNORE_D3D11_RENDER_BARRIERS=1`: Apple D3DMetal 4 controls.
- `DXMT_SHADER_CACHE=1`, `DXMT_SHADER_CACHE_PATH=<dir>`, `DXMT_METALFX_SPATIAL_SWAPCHAIN=1`, `DXMT_CONFIG="d3d11.metalSpatialUpscaleFactor=<scale>;d3d11.preferredMaxFrameRate=<fps>"`: Verified DXMT v0.81 binary controls.
