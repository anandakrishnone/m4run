#!/usr/bin/env bash
set -euo pipefail

# Build native Apple Silicon macOS SwiftUI app bundle: build/m4run.app (zero Electron/Node bloat)
REPO_DIR="$(cd "$(dirname "$0")/.." && pwd)"
APP_DIR="${REPO_DIR}/build/m4run.app"
INSTALL_APPS="${INSTALL_APPS:-1}"

echo "==> Compiling native SwiftUI m4run.app (arm64, -O)..."
mkdir -p "${APP_DIR}/Contents/MacOS" "${APP_DIR}/Contents/Resources"

swiftc -O -parse-as-library \
  -target arm64-apple-macosx14.0 \
  -framework SwiftUI \
  -framework AppKit \
  -framework GameController \
  "${REPO_DIR}/ui/Models.swift" \
  "${REPO_DIR}/ui/RunnerService.swift" \
  "${REPO_DIR}/ui/ContentView.swift" \
  "${REPO_DIR}/ui/M4RunApp.swift" \
  -o "${APP_DIR}/Contents/MacOS/m4run-ui"

cat << 'EOF' > "${APP_DIR}/Contents/Info.plist"
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleName</key>
  <string>m4run</string>
  <key>CFBundleDisplayName</key>
  <string>m4run</string>
  <key>CFBundleIdentifier</key>
  <string>dev.m4run.app</string>
  <key>CFBundleVersion</key>
  <string>0.1.0</string>
  <key>CFBundleShortVersionString</key>
  <string>0.1.0</string>
  <key>CFBundleExecutable</key>
  <string>m4run-ui</string>
  <key>CFBundlePackageType</key>
  <string>APPL</string>
  <key>LSMinimumSystemVersion</key>
  <string>14.0</string>
  <key>NSHighResolutionCapable</key>
  <true/>
  <key>GCSupportedGameControllers</key>
  <array>
    <dict><key>ProfileName</key><string>ExtendedGamepad</string></dict>
  </array>
</dict>
</plist>
EOF

# Ad-hoc sign so macOS Gatekeeper and GameController.framework run cleanly
codesign --force --deep --sign - "${APP_DIR}"
ls -lh "${APP_DIR}/Contents/MacOS/m4run-ui"

if [[ "${INSTALL_APPS}" == "1" ]]; then
  rm -rf "/Applications/m4run.app"
  cp -R "${APP_DIR}" "/Applications/m4run.app"
  echo "[OK] Installed native app -> /Applications/m4run.app"
fi
