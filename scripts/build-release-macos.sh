#!/usr/bin/env bash
set -euo pipefail

ROOT=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
VERSION=0.1.0-beta.1
NODE_VERSION=22.24.0
NODE_ARCHIVE="node-v${NODE_VERSION}-darwin-arm64.tar.gz"
NODE_SHA256=3c50870c74752340f1413be9b5005f1b1d71dbbe8e1a890a9425568614a75b5b
WORK="$ROOT/.packaging-work/macos"
TOOLS="$ROOT/.packaging-cache/macos-tools"
RELEASE="$ROOT/release"
APP="$RELEASE/Language Coach.app"
RES="$APP/Contents/Resources/language-coach"
DMG="$RELEASE/LanguageCoach-${VERSION}-macos-arm64.dmg"
ARCHIVE="$TOOLS/$NODE_ARCHIVE"
NODE_DIST="$WORK/node-v${NODE_VERSION}-darwin-arm64"

die(){ printf 'macOS release build: %s\n' "$*" >&2; exit 1; }
require(){ command -v "$1" >/dev/null 2>&1 || die "missing build prerequisite '$1'. Install it for the developer build only."; }
for tool in node npm flutter tar shasum hdiutil ditto iconutil sips codesign; do require "$tool"; done
[[ $(uname -s) == Darwin ]] || die 'macOS .app and DMG assembly require a macOS build host. Platform-independent launcher sources and tests can be prepared on Linux.'
[[ $(uname -m) == arm64 ]] || die 'the current release target is macOS Apple Silicon arm64.'
[[ $(node --version) == "v$NODE_VERSION" ]] || die "the build host must use Node.js v$NODE_VERSION to compile and test this locked project."

mkdir -p "$WORK" "$TOOLS" "$RELEASE"
flutter pub get --enforce-lockfile
flutter analyze
flutter test
flutter build web --release --no-web-resources-cdn
(cd "$ROOT/functions" && npm ci && npm test && npm run build)
node "$ROOT/packaging/macos/tests/launcher.test.mjs"

node "$ROOT/scripts/download-verified.mjs" "https://nodejs.org/dist/v${NODE_VERSION}/${NODE_ARCHIVE}" "$ARCHIVE" "$NODE_SHA256" 0644
if [[ ! -x "$NODE_DIST/bin/node" ]]; then
  rm -rf -- "$NODE_DIST"
  tar -xzf "$ARCHIVE" -C "$WORK"
fi
[[ -x "$NODE_DIST/bin/node" ]] || die 'verified Node.js archive did not contain bin/node.'
[[ $([[ -x "$NODE_DIST/bin/node" ]] && "$NODE_DIST/bin/node" --version) == "v$NODE_VERSION" ]] || die 'bundled runtime version mismatch.'
"$NODE_DIST/bin/node" --input-type=module -e "await import('node:sqlite'); console.log('Bundled Node.js '+process.version+' node:sqlite available.');"

rm -rf -- "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources" "$RES/runtime/bin" "$RES/functions/dist" "$RES/build"
cp "$ROOT/packaging/macos/Info.plist" "$APP/Contents/Info.plist"
cp "$ROOT/packaging/macos/LanguageCoach" "$APP/Contents/MacOS/LanguageCoach"
chmod 0755 "$APP/Contents/MacOS/LanguageCoach"
cp "$ROOT/packaging/macos/launcher.mjs" "$RES/launcher.mjs"
for file in server.js devices.js history.js preview.js practice.js; do cp "$ROOT/functions/dist/$file" "$RES/functions/dist/"; done
cp -a "$ROOT/build/web" "$RES/build/web"
cp "$NODE_DIST/bin/node" "$RES/runtime/bin/node"
chmod 0755 "$RES/runtime/bin/node"
cp "$NODE_DIST/LICENSE" "$RES/Node-LICENSE"
cp "$ROOT/LICENSE" "$RES/LICENSE"
cp "$ROOT/NOTICE" "$ROOT/THIRD_PARTY_NOTICES.md" "$RES/"
cp "$ROOT/packaging/macos/third-party-runtime-notices.md" "$RES/"
cp "$ROOT/README.md" "$ROOT/PRIVACY.md" "$ROOT/docs/macos-installation.md" "$RES/"

ICONSET="$WORK/LanguageCoach.iconset"
rm -rf -- "$ICONSET"
mkdir -p "$ICONSET"
node "$ROOT/packaging/linux/render-icon.mjs" "$ICONSET"
sips -s format png -z 16 16 "$ICONSET/language-coach-128.png" --out "$ICONSET/icon_16x16.png" >/dev/null
sips -s format png -z 32 32 "$ICONSET/language-coach-128.png" --out "$ICONSET/icon_16x16@2x.png" >/dev/null
sips -s format png -z 32 32 "$ICONSET/language-coach-128.png" --out "$ICONSET/icon_32x32.png" >/dev/null
sips -s format png -z 64 64 "$ICONSET/language-coach-128.png" --out "$ICONSET/icon_32x32@2x.png" >/dev/null
sips -s format png -z 128 128 "$ICONSET/language-coach-128.png" --out "$ICONSET/icon_128x128.png" >/dev/null
sips -s format png -z 256 256 "$ICONSET/language-coach-256.png" --out "$ICONSET/icon_128x128@2x.png" >/dev/null
cp "$ICONSET/language-coach-256.png" "$ICONSET/icon_256x256.png"
cp "$ICONSET/language-coach-512.png" "$ICONSET/icon_256x256@2x.png"
sips -s format png -z 512 512 "$ICONSET/language-coach-512.png" --out "$ICONSET/icon_512x512.png" >/dev/null
sips -s format png -z 1024 1024 "$ICONSET/language-coach-512.png" --out "$ICONSET/icon_512x512@2x.png" >/dev/null
iconutil -c icns "$ICONSET" -o "$APP/Contents/Resources/LanguageCoach.icns"

# Refuse packaging if a private database, credential file, or user backup entered the app tree.
if find "$APP" -type f \( -name '*.sqlite' -o -name '*.db' -o -name 'siwc-credentials.json' -o -name 'backup.json*' \) -print -quit | grep -q .; then
  die 'private learning or credential data was found in the application bundle.'
fi

SIGNING_STATUS='unsigned local beta; Developer ID signing/notarisation not requested'
if [[ -n "${MACOS_SIGN_IDENTITY:-}" ]]; then
  codesign --force --deep --options runtime --timestamp --entitlements "$ROOT/packaging/macos/entitlements.plist" --sign "$MACOS_SIGN_IDENTITY" "$APP"
  codesign --verify --deep --strict --verbose=2 "$APP"
  SIGNING_STATUS="signed with Developer ID identity ${MACOS_SIGN_IDENTITY}"
  if [[ -n "${MACOS_NOTARY_PROFILE:-}" ]]; then
    require xcrun
    xcrun notarytool submit "$APP" --keychain-profile "$MACOS_NOTARY_PROFILE" --wait
    xcrun stapler staple "$APP"
    SIGNING_STATUS="$SIGNING_STATUS; notarised and stapled"
  else
    SIGNING_STATUS="$SIGNING_STATUS; not notarised (set MACOS_NOTARY_PROFILE for notarisation)"
  fi
fi

DMG_STAGE="$WORK/dmg-stage"
rm -rf -- "$DMG_STAGE" "$DMG"
mkdir -p "$DMG_STAGE"
ditto "$APP" "$DMG_STAGE/Language Coach.app"
ln -s /Applications "$DMG_STAGE/Applications"
hdiutil create -quiet -volname 'Language Coach' -srcfolder "$DMG_STAGE" -ov -format UDZO "$DMG"
if [[ -n "${MACOS_SIGN_IDENTITY:-}" ]]; then codesign --force --timestamp --sign "$MACOS_SIGN_IDENTITY" "$DMG"; fi
shasum -a 256 "$DMG" > "$RELEASE/$(basename "$DMG").sha256"
BYTES=$(wc -c < "$DMG" | tr -d ' ')
HASH=$(shasum -a 256 "$DMG" | awk '{print $1}')
cat > "$RELEASE/MACOS_BUILD_REPORT.md" <<REPORT
# macOS build report

- Application: Language Coach $VERSION
- Target: macOS Apple Silicon arm64; minimum macOS 12.0 (needs independent validation)
- Bundled Node.js: $NODE_VERSION, official Node.js distribution, pinned SHA-256 verified
- SQLite: Node.js built-in node:sqlite
- DMG: $(basename "$DMG") ($BYTES bytes)
- SHA-256: $HASH
- Signing: $SIGNING_STATUS
- Data: \`~/Library/Application Support/Language Coach/\`; no user database or OAuth credential is included in the bundle
- Tests: Flutter and backend validation plus launcher unit tests; this report is written only on an Apple Silicon macOS build host
- Limitations: browser-based pronunciation depends on macOS/browser voices; Tailscale remains optional
REPORT
printf 'Built %s\n' "$DMG"
printf 'SHA-256 %s\n' "$HASH"
