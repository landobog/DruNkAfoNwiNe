#!/usr/bin/env bash
set -euo pipefail

APP_NAME="DruNkAfoNwiNe"
OUTPUT_DIR="${1:-dist}"
VERSION="${2:-0.1.0}"
ARCHIVE_NAME="${APP_NAME}-macOS-arm64.zip"

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT_DIR"

echo "==> Building ${APP_NAME} (release)..."
swift build -c release

BIN_DIR="$(swift build -c release --show-bin-path)"
EXECUTABLE="${BIN_DIR}/${APP_NAME}"
RESOURCE_BUNDLE="${BIN_DIR}/${APP_NAME}_${APP_NAME}App.bundle"
INFO_PLIST="${ROOT_DIR}/Config/Info.plist"

if [[ ! -x "$EXECUTABLE" ]]; then
  echo "ERROR: Missing compiled executable at ${EXECUTABLE}" >&2
  exit 1
fi

SPARKLE_FRAMEWORK=""
for candidate in \
  "${BIN_DIR}/Sparkle.framework" \
  "${ROOT_DIR}/.build/artifacts/sparkle/Sparkle/Sparkle.xcframework/macos-arm64_x86_64/Sparkle.framework"
do
  if [[ -d "$candidate" ]]; then
    SPARKLE_FRAMEWORK="$candidate"
    break
  fi
done

if [[ -z "$SPARKLE_FRAMEWORK" ]]; then
  SPARKLE_FRAMEWORK="$(find "${ROOT_DIR}/.build" -maxdepth 7 -name "Sparkle.framework" -type d | head -n 1 || true)"
fi

if [[ -z "$SPARKLE_FRAMEWORK" ]]; then
  echo "ERROR: Could not locate Sparkle.framework in .build/" >&2
  exit 1
fi

APP_DIR="${OUTPUT_DIR}/${APP_NAME}.app"
rm -rf "$OUTPUT_DIR"
mkdir -p "${APP_DIR}/Contents/MacOS" "${APP_DIR}/Contents/Frameworks" "${APP_DIR}/Contents/Resources"

echo "==> Assembling ${APP_DIR}..."
cp "$EXECUTABLE" "${APP_DIR}/Contents/MacOS/${APP_NAME}"
chmod 755 "${APP_DIR}/Contents/MacOS/${APP_NAME}"
cp "$INFO_PLIST" "${APP_DIR}/Contents/Info.plist"

# Stamp version into Info.plist inside the bundle.
/usr/libexec/PlistBuddy -c "Set :CFBundleShortVersionString ${VERSION}" "${APP_DIR}/Contents/Info.plist"

# Copy PkgInfo for classic macOS bundle detection.
printf "APPL????" > "${APP_DIR}/Contents/PkgInfo"

# Copy SwiftPM resource bundle into Contents/Resources/ (AppViewModel resolves it safely).
if [[ -d "$RESOURCE_BUNDLE" ]]; then
  ditto "$RESOURCE_BUNDLE" "${APP_DIR}/Contents/Resources/$(basename "$RESOURCE_BUNDLE")"
fi

# Embed Sparkle.framework preserving symlinks & Versions structure.
echo "==> Embedding Sparkle.framework from ${SPARKLE_FRAMEWORK}..."
ditto "$SPARKLE_FRAMEWORK" "${APP_DIR}/Contents/Frameworks/Sparkle.framework"

# Ensure executable rpath resolves @executable_path/../Frameworks.
if ! otool -l "${APP_DIR}/Contents/MacOS/${APP_NAME}" | grep -q "@executable_path/../Frameworks"; then
  install_name_tool -add_rpath "@executable_path/../Frameworks" "${APP_DIR}/Contents/MacOS/${APP_NAME}"
fi

echo "==> Ad-hoc signing bundle (inside-out)..."
codesign --force --sign - --deep "${APP_DIR}/Contents/Frameworks/Sparkle.framework"
codesign --force --sign - --deep "${APP_DIR}"

echo "==> Verifying bundle signature and linked libraries..."
codesign --verify --deep --strict --verbose=2 "${APP_DIR}"
otool -L "${APP_DIR}/Contents/MacOS/${APP_NAME}"

test -f "${APP_DIR}/Contents/Resources/${APP_NAME}_${APP_NAME}App.bundle/default-profiles.json" \
  || { echo "ERROR: default-profiles.json missing from packaged .app!" >&2; exit 1; }

echo "==> Creating ${OUTPUT_DIR}/${ARCHIVE_NAME}..."
ditto -c -k --sequesterRsrc --keepParent "$APP_DIR" "${OUTPUT_DIR}/${ARCHIVE_NAME}"
(
  cd "$OUTPUT_DIR"
  shasum -a 256 "$ARCHIVE_NAME" > "${ARCHIVE_NAME}.sha256"
)

echo "==> Done! Produced:"
ls -lh "${OUTPUT_DIR}/${ARCHIVE_NAME}" "${OUTPUT_DIR}/${ARCHIVE_NAME}.sha256"
