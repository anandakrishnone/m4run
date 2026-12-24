# Contributing Game Profiles to m4run

Contributions of verified Apple Silicon game profiles, engine presets, and performance fixes are welcome.

## Adding a Verified Game Profile

1. Scaffold a profile using the Steam AppID:
   ```bash
   m4run profile init <appid> --name "Game Title" --engine "Unreal Engine 4" --backend dxmt
   ```
2. Edit `profiles/<appid>.toml` following [profiles/TEMPLATE.toml](profiles/TEMPLATE.toml) and [SKILL.md](SKILL.md).
3. Validate the TOML schema and run unit tests:
   ```bash
   m4run profile validate <appid>
   cargo test
   ```
4. Record at least one real benchmark run with `--gpu-guard`:
   ```bash
   m4run run <appid> --gpu-guard --notes "M4 16GB | 1080p"
   m4run compare <appid>
   ```
5. Open a pull request containing:
   - `profiles/<appid>.toml` (with `status = "verified"` only if actually tested on Apple Silicon).
   - Hardware spec (e.g. `Apple M4 10-core GPU, 16 GB RAM, macOS 27.0.1`).
   - Exact `m4run compare <appid>` output (Avg FPS, 1% Low, p95 ms, stutters, GPU %).
   - Any known caveats (controller mapping, Steam Overlay toggle, online co-op vs `--direct`).

## Code Contributions

- Keep `Cargo.toml` zero-dependency (Rust `std` + macOS libc FFI only) so the binary stays fast and self-contained.
- Keep `gpu_guard.rs` strictly allowlist-based and async-signal-safe; never pause system daemons, audio drivers, terminals, or messaging bridges.
- Add unit tests for any new parser, validator, or safety rule.
- Ensure `cargo test`, `cargo build --release`, and `clang -Wall -Wextra` on `bench/m4bench.m` pass with zero warnings.
