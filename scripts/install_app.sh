#!/usr/bin/env bash
set -euo pipefail

APP_NAME="Mayhem Companion"
EXECUTABLE_NAME="MayhemCompanion"
BUNDLE_ID="com.veli.MayhemCompanion"
INSTALL_DIR="/Applications/${APP_NAME}.app"

echo "Building release binary..."
swift build -c release

BIN_PATH="$(swift build -c release --show-bin-path)/${EXECUTABLE_NAME}"
if [[ ! -f "${BIN_PATH}" ]]; then
  echo "Error: Release binary not found at ${BIN_PATH}"
  exit 1
fi

echo "Packaging ${INSTALL_DIR}..."
rm -rf "${INSTALL_DIR}"
mkdir -p "${INSTALL_DIR}/Contents/MacOS"
mkdir -p "${INSTALL_DIR}/Contents/Resources"

cp "${BIN_PATH}" "${INSTALL_DIR}/Contents/MacOS/${EXECUTABLE_NAME}"

cat > "${INSTALL_DIR}/Contents/Info.plist" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleDevelopmentRegion</key>
    <string>en</string>
    <key>CFBundleExecutable</key>
    <string>${EXECUTABLE_NAME}</string>
    <key>CFBundleIdentifier</key>
    <string>${BUNDLE_ID}</string>
    <key>CFBundleInfoDictionaryVersion</key>
    <string>6.0</string>
    <key>CFBundleName</key>
    <string>${APP_NAME}</string>
    <key>CFBundleDisplayName</key>
    <string>${APP_NAME}</string>
    <key>CFBundlePackageType</key>
    <string>APPL</string>
    <key>CFBundleShortVersionString</key>
    <string>1.0.0</string>
    <key>CFBundleVersion</key>
    <string>1</string>
    <key>LSMinimumSystemVersion</key>
    <string>14.0</string>
    <key>NSHighResolutionCapable</key>
    <true/>
    <key>NSPrincipalClass</key>
    <string>NSApplication</string>
</dict>
</plist>
EOF

echo "Ad-hoc signing app bundle..."
codesign --force --deep --sign - "${INSTALL_DIR}"

echo "Installed successfully to: ${INSTALL_DIR}"
echo "Launching ${APP_NAME}..."
open "${INSTALL_DIR}"
