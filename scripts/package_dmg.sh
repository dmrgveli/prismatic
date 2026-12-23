#!/usr/bin/env bash
set -euo pipefail

APP_NAME="Prismatic"
EXECUTABLE_NAME="MayhemCompanion"
BUNDLE_ID="com.prismatic.AramMayhemCompanion"
VERSION="1.3.0"
BUILD="12"

STAGE_DIR="/tmp/prismatic-dmg-stage"
APP_BUNDLE="${STAGE_DIR}/${APP_NAME}.app"
DMG_TMP="/tmp/Prismatic-macOS.dmg"
REPO_ROOT="$(cd "$(dirname "$0")/.." && pwd)"

echo "1/4 Building release binary..."
SDKROOT=/Library/Developer/CommandLineTools/SDKs/MacOSX26.5.sdk \
TMPDIR=/tmp CLANG_MODULE_CACHE_PATH=/tmp/clang-mod-cache \
  swift build -c release --disable-sandbox --cache-path /tmp/spm-cache --scratch-path /tmp/spm-build-26

BIN_PATH="/tmp/spm-build-26/release/${EXECUTABLE_NAME}"
if [[ ! -f "${BIN_PATH}" ]]; then
  echo "Error: Release binary not found at ${BIN_PATH}"
  exit 1
fi

echo "2/4 Installing Hextech Prismatic macOS App Icon (PrismaticIcon.icns)..."
rm -rf "${STAGE_DIR}" "${DMG_TMP}"
mkdir -p "${APP_BUNDLE}/Contents/MacOS" "${APP_BUNDLE}/Contents/Resources" "${APP_BUNDLE}/Contents/Resources/RankEmblems"
cp "${REPO_ROOT}/docs/icon/PrismaticIcon.icns" "${APP_BUNDLE}/Contents/Resources/PrismaticIcon.icns"
if [[ -d "${REPO_ROOT}/docs/rank_emblems" ]]; then
  cp "${REPO_ROOT}/docs/rank_emblems/"*.png "${APP_BUNDLE}/Contents/Resources/RankEmblems/" || true
fi

# Fonts (with their licences) and textures of the themes. Without them every theme falls back to system faces.
SKINS="${REPO_ROOT}/Sources/MayhemCompanion/Resources/Skins"
if [[ ! -d "${SKINS}/Fonts" || ! -d "${SKINS}/Textures" ]]; then
  echo "Error: theme resources not found at ${SKINS}"
  exit 1
fi
cp -R "${SKINS}" "${APP_BUNDLE}/Contents/Resources/Skins"

echo "3/4 Assembling ${APP_NAME}.app bundle..."
cp "${BIN_PATH}" "${APP_BUNDLE}/Contents/MacOS/${EXECUTABLE_NAME}"
chmod +x "${APP_BUNDLE}/Contents/MacOS/${EXECUTABLE_NAME}"

cat > "${APP_BUNDLE}/Contents/Info.plist" <<EOF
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
    <key>CFBundleIconFile</key>
    <string>PrismaticIcon</string>
    <key>CFBundlePackageType</key>
    <string>APPL</string>
    <key>CFBundleShortVersionString</key>
    <string>${VERSION}</string>
    <key>CFBundleVersion</key>
    <string>${BUILD}</string>
    <key>LSMinimumSystemVersion</key>
    <string>14.0</string>
    <key>NSHighResolutionCapable</key>
    <true/>
    <key>NSPrincipalClass</key>
    <string>NSApplication</string>
</dict>
</plist>
EOF

codesign --force --deep --sign - "${APP_BUNDLE}"
ln -s /Applications "${STAGE_DIR}/Applications"

echo "4/4 Creating compressed macOS installer DMG..."
hdiutil create -volname "${APP_NAME}" -srcfolder "${STAGE_DIR}" -ov -format UDZO "${DMG_TMP}"
ls -lh "${DMG_TMP}"
