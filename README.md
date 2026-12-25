<div align="center">

<picture>
  <source media="(prefers-color-scheme: dark)" srcset=".github/assets/header-dark.svg" />
  <source media="(prefers-color-scheme: light)" srcset=".github/assets/header-light.svg" />
  <img src=".github/assets/header-light.svg" alt="SteaMetal wordmark" width="296" height="56" />
</picture>

<h1>SteaMetal</h1>

<p><strong>Apple Silicon 60 FPS Steam game runner, GPU guard, and nanosecond Metal frametime profiler.</strong></p>
<p>Zero-dependency 560 KB Rust CLI + 99 KB universal Metal hook · Direct 1-hop DX11/DX12 to Metal · 0 MB Windows Steam Chromium</p>

<p>
  <a href="https://github.com/anandakrishnone/steametal/blob/main/LICENSE"><picture><source media="(prefers-color-scheme: dark)" srcset="https://img.shields.io/badge/license-MIT-181A1F?style=flat&labelColor=0B0C0F" /><source media="(prefers-color-scheme: light)" srcset="https://img.shields.io/badge/license-MIT-101114?style=flat&labelColor=F4F5F7" /><img src="https://img.shields.io/badge/license-MIT-101114?style=flat&labelColor=F4F5F7" alt="MIT license" /></picture></a>
  <a href="#build-from-source"><picture><source media="(prefers-color-scheme: dark)" srcset="https://img.shields.io/badge/rust-0_crates-181A1F?style=flat&labelColor=0B0C0F" /><source media="(prefers-color-scheme: light)" srcset="https://img.shields.io/badge/rust-0_crates-101114?style=flat&labelColor=F4F5F7" /><img src="https://img.shields.io/badge/rust-0_crates-101114?style=flat&labelColor=F4F5F7" alt="Zero external Rust crates" /></picture></a>
  <a href="#architecture"><picture><source media="(prefers-color-scheme: dark)" srcset="https://img.shields.io/badge/platform-Apple_Silicon_macOS-181A1F?style=flat&labelColor=0B0C0F" /><source media="(prefers-color-scheme: light)" srcset="https://img.shields.io/badge/platform-Apple_Silicon_macOS-101114?style=flat&labelColor=F4F5F7" /><img src="https://img.shields.io/badge/platform-Apple_Silicon_macOS-101114?style=flat&labelColor=F4F5F7" alt="Apple Silicon macOS" /></picture></a>
  <a href="SKILL.md"><picture><source media="(prefers-color-scheme: dark)" srcset="https://img.shields.io/badge/agents-SKILL.md_+_llms.txt-181A1F?style=flat&labelColor=0B0C0F" /><source media="(prefers-color-scheme: light)" srcset="https://img.shields.io/badge/agents-SKILL.md_+_llms.txt-101114?style=flat&labelColor=F4F5F7" /><img src="https://img.shields.io/badge/agents-SKILL.md_+_llms.txt-101114?style=flat&labelColor=F4F5F7" alt="Agent skill included" /></picture></a>
</p>

<p>
  <a href="#quick-start">Quick Start</a>&nbsp;·&nbsp;<a href="#capabilities">Capabilities</a>&nbsp;·&nbsp;<a href="#architecture">Architecture</a>&nbsp;·&nbsp;<a href="#benchmarks">Benchmarks</a>&nbsp;·&nbsp;<a href="#adding-games-for-humans-and-ai-agents">Add Games (Agents)</a>&nbsp;·&nbsp;<a href="#cli-reference">CLI</a>
</p>

</div>

---

`m4run` runs Windows x64 Steam games directly on Apple Silicon macOS with 1-hop DirectX-to-Metal translation (`DXMT v0.81 + Mach MSync` for DX11, `Apple D3DMetal 4 + MTL4` for DX12), automatic background GPU contention cleanup, and nanosecond per-frame Metal telemetry. It avoids Windows `steam.exe` Chromium bloat, double-hop Vulkan wrappers, and multi-gigabyte prefix duplication.

## Quick Start

<p>
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset=".github/assets/icons/quickstart-dark.svg" />
    <source media="(prefers-color-scheme: light)" srcset=".github/assets/icons/quickstart-light.svg" />
    <img src=".github/assets/icons/quickstart-light.svg" alt="Quick Start" width="118" height="24" />
  </picture>
</p>

```bash
git clone https://github.com/anandakrishnone/steametal.git
cd steametal
./scripts/setup.sh            # builds m4run, compiles libm4bench.dylib, installs DXMT + WineCX + DepotDownloader
m4run init-dxmt               # initializes WineCX 24.0.7 + Mach MSync + DXMT v0.81 prefix
m4run download 1426210 --qr   # downloads It Takes Two natively on ARM64 (16 streams, 0 MB Chromium)
m4run run 1426210 --gpu-guard # suspends background browser GPU hogs, applies UE4 tuning, launches & profiles
```

<details>
<summary>Machine-readable setup for AI coding agents (SKILL.md &amp; llms.txt)</summary>

Point your agent (Antigravity, Claude Code, Codex, Cursor, or Gemini CLI) at [SKILL.md](SKILL.md) or [llms.txt](llms.txt) to inspect a Steam AppID, generate a validated `profiles/<appid>.toml`, benchmark backends head-to-head via `m4run compare <appid> --json`, and submit a profile PR.

</details>

## Capabilities

<div align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset=".github/assets/features-dark.svg" />
    <source media="(prefers-color-scheme: light)" srcset=".github/assets/features-light.svg" />
    <img src=".github/assets/features-light.svg" alt="m4run six core capabilities" width="100%" />
  </picture>
</div>

<p>
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset=".github/assets/icons/engines-dark.svg" />
    <source media="(prefers-color-scheme: light)" srcset=".github/assets/icons/engines-light.svg" />
    <img src=".github/assets/icons/engines-light.svg" alt="Engine Modes" width="136" height="24" />
  </picture>
</p>

| Mode | Engine Stack | Sync | Best For |
| :--- | :--- | :--- | :--- |
| `--mode dxmt` | WineCX 24.0.7 + DXMT v0.81 (1-hop DX11 -> Metal) + MetalFX Spatial | Mach `MSync` | DirectX 11 games (Unity, UE4 DX11) |
| `--mode metal4` | GPTK 4 + Apple D3DMetal 4 (`D3DM_MTL4=1`) + `-dx12` | `ESync` | DirectX 12 games (UE4 `-dx12`, UE5, modern AAA) |
| `--mode tuned` | GPTK 3.0 + Apple D3DMetal 3.0 | `ESync` | Stable D3DMetal fallback |
| `--mode raw` | Stock Wine Staging 11.23 (WineD3D OpenGL 4.1) | None | Control baseline for A/B benchmarks |

<details>
<summary>Honest scope boundaries (what m4run does not do)</summary>

- **Kernel anti-cheat games** (Valorant, Fortnite, Destiny 2, Apex Legends, EA FC) do not run on macOS under any Wine or GPTK layer.
- **CPU translation stays on Rosetta 2** because Apple Silicon restricts hardware x86 TSO mode to Rosetta 2; a user-space software x86 JIT would be slower.
- **Online Steamworks/EA Friend's Pass lobbies** may require launching via Steam (`--steam`) instead of `--direct`.
- **Optional D3DMetal 4 (`--mode metal4`)** requires Apple's Game Porting Toolkit 4 D3DMetal framework on macOS 26/27; the open-source `--mode dxmt` and `--mode tuned` paths work out of the box via `scripts/setup.sh`.

</details>

## Architecture

<div align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset=".github/assets/architecture-dark.svg" />
    <source media="(prefers-color-scheme: light)" srcset=".github/assets/architecture-light.svg" />
    <img src=".github/assets/architecture-light.svg" alt="m4run architecture flow" width="100%" />
  </picture>
</div>

`m4run` keeps the runtime boundary to a single Metal translation hop and zero subprocess forks during gameplay. Before launch, `gpu_guard.rs` records and suspends (`SIGSTOP`) safe Chromium/Electron GPU helpers using an async-signal-safe PID table with guaranteed `Drop` / `SIGINT` resume, while `macos_native.m` reads `IOAccelerator`, `libproc`, and `NSProcessInfo` thermal/power state directly in-process (`0.81 ms` per sample vs `36.43 ms` for `ioreg` + `ps`). Inside the game, `libm4bench.dylib` swizzles `-[CAMetalLayer nextDrawable]` with zero-lock thread-local batching (acquiring `os_unfair_lock` once per 128 frames), pins the render thread to Apple Silicon Performance cores (`QOS_CLASS_USER_INTERACTIVE`), clears `displaySyncEnabled` 30 FPS cliffs, and paces frames via Mach `mach_wait_until()`.

## Benchmarks

Measured on **Apple M4** (4P + 6E cores, 10-core Metal 4 GPU, 16 GB Unified RAM, macOS 27.0.1, 4K 60 Hz display).

<div align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset=".github/assets/benchmarks-dark.svg" />
    <source media="(prefers-color-scheme: light)" srcset=".github/assets/benchmarks-light.svg" />
    <img src=".github/assets/benchmarks-light.svg" alt="Measured Apple M4 benchmarks" width="100%" />
  </picture>
</div>

*Note: Head-to-head **It Takes Two** (`1426210`) `DXMT + MSync` vs `D3DMetal 4 + -dx12` frametime benchmarks with GPU Guard enabled are logged directly via `m4run compare 1426210` and updated as runs complete.*

## Adding Games (For Humans and AI Agents)

<p>
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset=".github/assets/icons/agents-dark.svg" />
    <source media="(prefers-color-scheme: light)" srcset=".github/assets/icons/agents-light.svg" />
    <img src=".github/assets/icons/agents-light.svg" alt="Add Games via AI Agents" width="212" height="24" />
  </picture>
</p>

Every game's compatibility rules live in a single declarative TOML file at `profiles/<steam_appid>.toml` (see [profiles/TEMPLATE.toml](profiles/TEMPLATE.toml), [profiles/1426210.toml](profiles/1426210.toml), and [profiles/894020.toml](profiles/894020.toml)). Both humans and AI coding agents follow the exact same 5-step workflow:

1. **Scaffold a profile:** `m4run profile init <appid> --name "Game Title" --engine "Unreal Engine 4" --backend dxmt`
2. **Fill executable & engine config:** Inspect the downloaded directory under `~/.m4run/steamapps/common/`, set `install_dir_name`, `exe_rel_path`, `graphics_api`, `launch_args`, and optional `[ue_engine_ini]` / `[env]` keys.
3. **Validate the schema:** `m4run profile validate <appid>`
4. **Race backends scientifically:** Run `m4run run <appid> --mode dxmt --gpu-guard --uncap` vs `m4run run <appid> --mode metal4 --dx12 --gpu-guard --uncap`, then read structured results with `m4run compare <appid> --json`.
5. **Lock the winning preset & open a PR:** Set `preferred_backend`, `target_fps`, `metalfx_scale`, and `status = "verified"` (see [CONTRIBUTING.md](CONTRIBUTING.md)).

### Prompt for Your AI Coding Agent

Copy-paste this directly into Antigravity, Claude Code, Codex, Cursor, or Gemini CLI inside a checkout of `m4run`:

```text
Read SKILL.md and profiles/TEMPLATE.toml. Add and verify Apple Silicon 60 FPS support for Steam AppID <APPID>.
1. Scaffold profiles/<APPID>.toml with `m4run profile init <APPID>`.
2. Inspect the game engine, DX11/DX12 support, executable path, and config paths (UE4/UE5 INI or Unity XML).
3. Validate with `m4run profile validate <APPID>`.
4. Benchmark `--mode dxmt` vs `--mode metal4` with `--gpu-guard` and inspect `m4run compare <APPID> --json`.
5. Diagnose GPU-bound vs CPU/sync-bound bottlenecks, tune until avg >= 60 FPS and p95 <= 20 ms, and update the profile.
```

See [SKILL.md](SKILL.md) for the full diagnostic decision tree, engine-specific config patterns, and benchmark acceptance criteria.

## CLI Reference

```bash
# Native macOS SwiftUI interface (zero Electron/Node bloat)
./scripts/build_app.sh                            # compiles native arm64 SwiftUI app -> /Applications/m4run.app
open /Applications/m4run.app                      # live M4 GPU sparkline, controller tester, 1-click Play & benchmarks

# Diagnostics & setup
m4run doctor                                      # verify M4 hardware, engines, DXMT, Metal 4, prefixes
m4run init-dxmt                                   # build WineCX 24.0.7 + Mach MSync + DXMT v0.81 prefix
m4run gpu-guard --dry-run                         # preview background GPU helpers that would be paused
m4run resume                                      # manually resume any paused processes

# Steam downloads & profiles
m4run download <appid> --qr                       # native ARM64 Steam download (16 parallel streams)
m4run profiles                                    # list all game profiles and local install status
m4run profile init <appid> --name "Title"         # create profiles/<appid>.toml template
m4run profile validate [appid]                    # validate one or all profile TOML files

# Launch, tune & benchmark
m4run run <appid> --gpu-guard                     # launch using profile defaults + safe GPU pause/resume
m4run run <appid> --mode dxmt --metalfx 1.5 --gpu-guard   # DX11 -> Metal + 1.5x MetalFX Spatial Upscaling
m4run run <appid> --mode metal4 --dx12 --pace 60 --gpu-guard  # DX12 -> Metal 4 + microsecond 60 FPS pacer
m4run clone <appid> --mode dxmt                   # 0-byte APFS clonefile(2) isolated prefix
m4run compare <appid> [--json]                    # print benchmark table or machine-readable JSON
m4run kill                                        # stop all running Wine processes
```

## Build from Source

<p>
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset=".github/assets/icons/build-dark.svg" />
    <source media="(prefers-color-scheme: light)" srcset=".github/assets/icons/build-light.svg" />
    <img src=".github/assets/icons/build-light.svg" alt="Build and Test from Source" width="204" height="24" />
  </picture>
</p>

Requires macOS on Apple Silicon, Xcode Command Line Tools (`clang`, `codesign`), and Rust 1.75+ (zero external crate dependencies).

```bash
cargo test                                        # runs 8 unit tests (IOKit, libproc, GPU Guard, TOML, CSV/JSON)
cargo build --release                             # produces 560 KB LTO-stripped binary at target/release/m4run
./scripts/build_app.sh                            # compiles native arm64 SwiftUI app -> /Applications/m4run.app
INSTALL_ENGINES=0 ./scripts/setup.sh              # rebuilds binary & universal libm4bench.dylib without re-downloading engines
```

---

<div align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset=".github/assets/footer-divider-dark.svg" />
    <source media="(prefers-color-scheme: light)" srcset=".github/assets/footer-divider-light.svg" />
    <img src=".github/assets/footer-divider-light.svg" alt="" width="112" height="8" />
  </picture>
  <p>Built for Apple Silicon with Rust, Metal, DXMT, Wine 10, and DepotDownloader · MIT License</p>
  <p><sub>Independent open-source macOS project. Not affiliated with Valve Corporation or Apple Inc.</sub></p>
</div>
