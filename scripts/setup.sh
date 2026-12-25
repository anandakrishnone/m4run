#!/usr/bin/env bash
set -euo pipefail

# m4run one-command bootstrap for Apple Silicon macOS
# Builds the Rust runner, compiles & ad-hoc signs the universal Metal profiler dylib,
# and optionally installs open-source runtimes (DepotDownloader, DXMT v0.81, WineCX 24.0.7, GPTK 3.0).

REPO_DIR="$(cd "$(dirname "$0")/.." && pwd)"
M4RUN_HOME="${HOME}/.m4run"
INSTALL_ENGINES="${INSTALL_ENGINES:-1}"

echo "==> Building m4run (release, LTO)..."
cd "${REPO_DIR}"
cargo build --release
mkdir -p "${HOME}/.local/bin" "${M4RUN_HOME}/lib" "${M4RUN_HOME}/engines" "${M4RUN_HOME}/backends" "${M4RUN_HOME}/tools/depotdownloader" "${M4RUN_HOME}/profiles"
ln -sf "${REPO_DIR}/target/release/m4run" "${HOME}/.local/bin/m4run"

echo "==> Compiling universal libm4bench.dylib (x86_64 + arm64)..."
clang -dynamiclib -arch x86_64 -arch arm64 -O3 \
  -framework Foundation -framework QuartzCore \
  "${REPO_DIR}/bench/m4bench.m" \
  -o "${M4RUN_HOME}/lib/libm4bench.dylib"
codesign -f -s - "${M4RUN_HOME}/lib/libm4bench.dylib"

# Sync starter game profiles into ~/.m4run/profiles if not customized
cp -n "${REPO_DIR}/profiles/"*.toml "${M4RUN_HOME}/profiles/" 2>/dev/null || true

if [[ "${INSTALL_ENGINES}" == "1" ]]; then
  # 1. Native ARM64 DepotDownloader (bypasses Windows steam.exe Chromium bloat)
  if [[ ! -x "${M4RUN_HOME}/tools/depotdownloader/DepotDownloader" ]]; then
    echo "==> Installing DepotDownloader (macOS arm64)..."
    curl -sL "https://github.com/SteamRE/DepotDownloader/releases/download/DepotDownloader_3.4.0/DepotDownloader-macos-arm64.zip" -o /tmp/depotdownloader.zip
    unzip -qo /tmp/depotdownloader.zip -d "${M4RUN_HOME}/tools/depotdownloader"
    chmod +x "${M4RUN_HOME}/tools/depotdownloader/DepotDownloader"
    rm -f /tmp/depotdownloader.zip
  fi

  # 2. DXMT v0.81 (1-hop DirectX 11 -> Metal + MetalFX Spatial Upscaling)
  if [[ ! -d "${M4RUN_HOME}/backends/dxmt-0.81/v0.81" ]]; then
    echo "==> Installing DXMT v0.81..."
    mkdir -p "${M4RUN_HOME}/backends/dxmt-0.81"
    curl -sL "https://github.com/3Shain/dxmt/releases/download/v0.81/dxmt-v0.81-builtin.tar.gz" -o /tmp/dxmt.tar.gz
    tar -xzf /tmp/dxmt.tar.gz -C "${M4RUN_HOME}/backends/dxmt-0.81"
    rm -f /tmp/dxmt.tar.gz
  fi

  # 3. Wine 10.0 (Sikarugir) open-source engine (MSync + DXMT Metal view exports + 2026 Steam fix)
  if [[ ! -d "${M4RUN_HOME}/engines/wine-sk10/wswine.bundle" ]]; then
    echo "==> Installing Wine 10.0 (MSync + DXMT)..."
    mkdir -p "${M4RUN_HOME}/engines/wine-sk10"
    curl -sL "https://github.com/Sikarugir-App/Engines/releases/download/v1.0/WS12WineSikarugir10.0_8.tar.xz" -o /tmp/winesk10.tar.xz
    tar -xf /tmp/winesk10.tar.xz -C "${M4RUN_HOME}/engines/wine-sk10"
    rm -f /tmp/winesk10.tar.xz
  fi

  # 4. Sikarugir Template Frameworks (shared dylibs for WineCX 24.0.7)
  if [[ ! -d "${M4RUN_HOME}/engines/wine-cx-fw/Template-1.0.31.app" ]]; then
    echo "==> Installing WineCX companion frameworks..."
    mkdir -p "${M4RUN_HOME}/engines/wine-cx-fw"
    curl -sL "https://github.com/Sikarugir-App/Wrapper/releases/download/v1.0/Template-1.0.31.tar.xz" -o /tmp/template.tar.xz
    tar -xf /tmp/template.tar.xz -C "${M4RUN_HOME}/engines/wine-cx-fw"
    rm -f /tmp/template.tar.xz
  fi

  # 5. Gcenx Game Porting Toolkit 3.0 (D3DMetal 3.0; optional Metal 4 upgrade via Apple GPTK 4)
  if [[ ! -d "${M4RUN_HOME}/engines/gptk3/Game Porting Toolkit.app" ]]; then
    echo "==> Installing Gcenx Game Porting Toolkit 3.0-3..."
    mkdir -p "${M4RUN_HOME}/engines/gptk3"
    curl -sL "https://github.com/Gcenx/game-porting-toolkit/releases/download/Game-Porting-Toolkit-3.0-3/game-porting-toolkit-3.0-3.tar.xz" -o /tmp/gptk3.tar.xz
    tar -xf /tmp/gptk3.tar.xz -C "${M4RUN_HOME}/engines/gptk3"
    rm -f /tmp/gptk3.tar.xz
  fi
fi

echo "==> Running m4run doctor..."
"${HOME}/.local/bin/m4run" doctor
echo ""
echo "[DONE] Ensure ~/.local/bin is in your PATH, then run: m4run init-dxmt"
