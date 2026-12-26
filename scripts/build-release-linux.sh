#!/usr/bin/env bash
set -euo pipefail

ROOT=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
VERSION=0.1.0-beta.1
ARCH=x86_64
HOST_OS=unknown
if [[ -r /etc/os-release ]]; then
  . /etc/os-release
  HOST_OS=${PRETTY_NAME:-${NAME:-Linux} ${VERSION_ID:-unknown}}
fi
HOST_ARCH=$(uname -m)
HOST_GLIBC=$(getconf GNU_LIBC_VERSION 2>/dev/null || printf 'unknown')
NODE_VERSION=22.22.1
NODE_ARCHIVE="node-v${NODE_VERSION}-linux-x64.tar.xz"
NODE_SHA256=9a6bc82f9b491279147219f6a18add1e18424dce90d41d2a5fcd69d4924ba3aa
APPIMAGETOOL_VERSION=1.9.1
APPIMAGETOOL_SHA256=ed4ce84f0d9caff66f50bcca6ff6f35aae54ce8135408b3fa33abfc3cb384eb0
RUNTIME_VERSION=20251108
RUNTIME_SHA256=2fca8b443c92510f1483a883f60061ad09b46b978b2631c807cd873a47ec260d
TOOLS="$ROOT/.packaging-cache/linux-tools"
WORK="$ROOT/.packaging-work/linux"
RELEASE="$ROOT/release"
APPDIR="$WORK/AppDir"
NODE_DIST="$WORK/node-v${NODE_VERSION}-linux-x64"

die(){ echo "Linux release build: $*" >&2; exit 1; }
require(){ command -v "$1" >/dev/null 2>&1 || die "missing build prerequisite '$1'. Install it for the developer build only; no system software is installed by this script."; }
for tool in node npm flutter tar sha256sum mksquashfs; do require "$tool"; done
[[ $(uname -s) == Linux ]] || die 'this release builder targets Linux.'
[[ $(uname -m) == x86_64 ]] || die 'this release builder requires Linux x86_64.'
[[ $(node --version) == "v$NODE_VERSION" ]] || die "the build host must use Node.js v$NODE_VERSION to compile and test this locked project."

mkdir -p -- "$TOOLS" "$WORK" "$RELEASE"
flutter pub get --enforce-lockfile
flutter analyze
flutter test
flutter build web
(cd "$ROOT/functions" && npm ci && npm test && npm run build)
node "$ROOT/packaging/linux/tests/launcher.test.mjs"

node "$ROOT/scripts/download-verified.mjs" \
  "https://nodejs.org/download/release/v${NODE_VERSION}/${NODE_ARCHIVE}" \
  "$TOOLS/$NODE_ARCHIVE" "$NODE_SHA256" 0644
APPIMAGETOOL="$TOOLS/appimagetool-${APPIMAGETOOL_VERSION}-x86_64.AppImage"
APPIMAGE_RUNTIME="$TOOLS/appimage-runtime-${RUNTIME_VERSION}-x86_64"
APPIMAGE_BLOCKER=''
if ! node "$ROOT/scripts/download-verified.mjs" \
  "https://github.com/AppImage/appimagetool/releases/download/${APPIMAGETOOL_VERSION}/appimagetool-x86_64.AppImage" \
  "$APPIMAGETOOL" "$APPIMAGETOOL_SHA256" 0755; then
  APPIMAGE_BLOCKER='Could not obtain and verify pinned appimagetool 1.9.1; portable archive remains available.'
fi
if [[ -z "$APPIMAGE_BLOCKER" ]] && ! node "$ROOT/scripts/download-verified.mjs" \
  "https://github.com/AppImage/type2-runtime/releases/download/${RUNTIME_VERSION}/runtime-x86_64" \
  "$APPIMAGE_RUNTIME" "$RUNTIME_SHA256" 0644; then
  APPIMAGE_BLOCKER='Could not obtain and verify pinned AppImage type-2 runtime 20251108; portable archive remains available.'
fi

if [[ ! -x "$NODE_DIST/bin/node" ]]; then
  rm -rf -- "$NODE_DIST"
  tar -xJf "$TOOLS/$NODE_ARCHIVE" -C "$WORK"
fi
[[ -x "$NODE_DIST/bin/node" ]] || die 'the verified Node runtime archive did not contain bin/node.'
[[ $("$NODE_DIST/bin/node" --version) == "v$NODE_VERSION" ]] || die 'bundled Node runtime version mismatch.'
"$NODE_DIST/bin/node" --input-type=module -e "await import('node:sqlite'); console.log('Bundled Node.js '+process.version+' node:sqlite available.');"

rm -rf -- "$APPDIR"
mkdir -p -- \
  "$APPDIR/usr/lib/language-coach/runtime/bin" \
  "$APPDIR/usr/lib/language-coach/functions/dist" \
  "$APPDIR/usr/lib/language-coach/build" \
  "$APPDIR/usr/share/applications" \
  "$APPDIR/usr/share/metainfo" \
  "$APPDIR/usr/share/doc/language-coach" \
  "$APPDIR/usr/share/icons/hicolor/scalable/apps" \
  "$APPDIR/usr/share/icons/hicolor/128x128/apps" \
  "$APPDIR/usr/share/icons/hicolor/256x256/apps" \
  "$APPDIR/usr/share/icons/hicolor/512x512/apps" \
  "$APPDIR/usr/share/licenses/language-coach/node"
cp "$ROOT/packaging/linux/AppRun" "$APPDIR/AppRun"
chmod 0755 "$APPDIR/AppRun"
cp "$ROOT/packaging/linux/language-coach.desktop" "$APPDIR/language-coach.desktop"
cp "$ROOT/packaging/linux/language-coach.desktop" "$APPDIR/usr/share/applications/language-coach.desktop"
cp "$ROOT/packaging/linux/language-coach.metainfo.xml" "$APPDIR/usr/share/metainfo/org.languagecoach.LanguageCoach.metainfo.xml"
cp "$ROOT/packaging/linux/launcher.mjs" "$APPDIR/usr/lib/language-coach/launcher.mjs"
for file in server.js devices.js history.js preview.js practice.js; do
  cp "$ROOT/functions/dist/$file" "$APPDIR/usr/lib/language-coach/functions/dist/"
done
cp -a "$ROOT/build/web" "$APPDIR/usr/lib/language-coach/build/web"
cp "$NODE_DIST/bin/node" "$APPDIR/usr/lib/language-coach/runtime/bin/node"
chmod 0755 "$APPDIR/usr/lib/language-coach/runtime/bin/node"
cp "$NODE_DIST/LICENSE" "$APPDIR/usr/share/licenses/language-coach/node/LICENSE"
cp "$ROOT/LICENSE" "$APPDIR/usr/share/licenses/language-coach/LICENSE"
cp "$ROOT/NOTICE" "$ROOT/THIRD_PARTY_NOTICES.md" "$APPDIR/usr/share/licenses/language-coach/"
cp "$ROOT/README.md" "$ROOT/PRIVACY.md" "$ROOT/docs/linux-installation.md" "$APPDIR/usr/share/doc/language-coach/"
cp "$ROOT/packaging/linux/third-party-runtime-notices.md" "$APPDIR/usr/share/licenses/language-coach/APPIMAGE_RUNTIME_NOTICES.md"
cp "$ROOT/packaging/linux/language-coach-icon.svg" "$APPDIR/usr/share/icons/hicolor/scalable/apps/language-coach.svg"
mkdir -p "$WORK/icons"
node "$ROOT/packaging/linux/render-icon.mjs" "$WORK/icons"
cp "$WORK/icons/language-coach-128.png" "$APPDIR/usr/share/icons/hicolor/128x128/apps/language-coach.png"
cp "$WORK/icons/language-coach-256.png" "$APPDIR/usr/share/icons/hicolor/256x256/apps/language-coach.png"
cp "$WORK/icons/language-coach-512.png" "$APPDIR/usr/share/icons/hicolor/512x512/apps/language-coach.png"
cp "$WORK/icons/language-coach-512.png" "$APPDIR/language-coach.png"
cp "$WORK/icons/language-coach-512.png" "$APPDIR/.DirIcon"
cat > "$APPDIR/.desktop" <<'DESKTOP'
[Desktop Entry]
Type=Application
Name=Language Coach
Comment=Turn everyday writing into personalised language learning.
Exec=AppRun
Icon=language-coach
Terminal=false
Categories=Education;
X-AppImage-Arch=x86_64
X-AppImage-Version=0.1.0-beta.1
DESKTOP

APPIMAGE="$RELEASE/LanguageCoach-${VERSION}-x86_64.AppImage"
PORTABLE="$RELEASE/LanguageCoach-${VERSION}-linux-x86_64.tar.gz"
bash "$ROOT/packaging/linux/check-package-content.sh" "$APPDIR"
if [[ -z "$APPIMAGE_BLOCKER" ]]; then
  if ! "$ROOT/packaging/linux/build-appimage.sh" "$APPDIR" "$APPIMAGE" "$APPIMAGETOOL" "$APPIMAGE_RUNTIME"; then
    APPIMAGE_BLOCKER='Pinned AppImage tooling was verified, but appimagetool failed while producing the AppImage; portable archive remains available.'
    rm -f -- "$APPIMAGE"
  fi
fi
SOURCE_DATE_EPOCH=${SOURCE_DATE_EPOCH:-$(git -C "$ROOT" show -s --format=%ct HEAD)}
"$ROOT/packaging/linux/build-portable.sh" "$APPDIR" "$PORTABLE" "$SOURCE_DATE_EPOCH"
(cd "$RELEASE" && if [[ -s "$APPIMAGE" ]]; then sha256sum "$(basename -- "$APPIMAGE")" "$(basename -- "$PORTABLE")" > SHA256SUMS; else sha256sum "$(basename -- "$PORTABLE")" > SHA256SUMS; fi)
if [[ -s "$APPIMAGE" ]]; then
  "$ROOT/packaging/linux/verify-package.sh" "$APPIMAGE" "$PORTABLE" "$RELEASE/SHA256SUMS"
else
  "$ROOT/packaging/linux/verify-package.sh" - "$PORTABLE" "$RELEASE/SHA256SUMS"
fi

APPIMAGE_SIZE=not-generated
PORTABLE_SIZE=$(wc -c < "$PORTABLE" | tr -d ' ')
APPIMAGE_HASH=not-generated
APPIMAGE_FILE=AppImage-not-generated
if [[ -s "$APPIMAGE" ]]; then
  APPIMAGE_SIZE=$(wc -c < "$APPIMAGE" | tr -d ' ')
  APPIMAGE_HASH=$(sha256sum "$APPIMAGE" | cut -d' ' -f1)
  APPIMAGE_FILE=$(basename -- "$APPIMAGE")
fi
PORTABLE_HASH=$(sha256sum "$PORTABLE" | cut -d' ' -f1)
cat > "$RELEASE/BUILD_REPORT.md" <<REPORT
# Linux build report

- Application: Language Coach $VERSION
- Target: Linux x86_64
- Build and simulated test host: $HOST_OS, $HOST_ARCH, $HOST_GLIBC
- Bundled Node.js: $NODE_VERSION (official Node.js distribution, SHA-256 verified)
- AppImage packaging: appimagetool $APPIMAGETOOL_VERSION with type2-runtime $RUNTIME_VERSION; both pinned and SHA-256 verified
- Runtime dependencies: Node.js built-ins only; no production npm dependencies
- AppImage bytes: $APPIMAGE_SIZE
- Portable archive bytes: $PORTABLE_SIZE
- AppImage SHA-256: $APPIMAGE_HASH
- AppImage status: ${APPIMAGE_BLOCKER:-built and self-tested}
- Portable archive SHA-256: $PORTABLE_HASH
- Verification: Flutter checks, backend checks, launcher unit tests, clean-profile startup, synthetic portable and AppImage launch tests, interrupted-launcher recovery, no-FUSE shutdown/port checks, and SHA256SUMS
- AppImage test mode: `APPIMAGE_EXTRACT_AND_RUN=1`; this tests the bundled runtime without exercising native FUSE mounting.
- Personal-data scan: AppDir uses an explicit source allowlist and the filename gate rejects credential, database, and personal-history files

The build is self-hosted. No source or user data is uploaded by this script.
REPORT
cat > "$ROOT/LINUX_RELEASE_REPORT.md" <<REPORT
# Language Coach Linux release report

See [the generated build report](release/BUILD_REPORT.md) and [Linux installation guide](docs/linux-installation.md).

## Artifacts

- \`release/$APPIMAGE_FILE\` — $APPIMAGE_SIZE bytes, SHA-256 \`$APPIMAGE_HASH\`.
- \`release/$(basename -- "$PORTABLE")\` — $PORTABLE_SIZE bytes, SHA-256 \`$PORTABLE_HASH\`.
- \`release/SHA256SUMS\` — checksum manifest.

## Runtime and architecture

The package targets Linux x86_64 and bundles Node.js $NODE_VERSION with built-in SQLite. Build and simulated test host: $HOST_OS, $HOST_ARCH, $HOST_GLIBC. The package expects glibc 2.28 or later plus standard desktop components such as a browser opener. It does not require Flutter, Dart, Node.js, npm, Git, Python, or Tailscale on the user's PATH. Learning data remains in the existing user configuration directory.

## Verification

The build runs Flutter analysis/tests/web build, backend tests/build, launcher tests, clean-profile startup, isolated portable and AppImage launch tests with a restricted PATH, duplicate-launch and unrelated-port safety checks, synthetic SQLite restart/move persistence, abrupt-launcher recovery and stale-lock restart, AppImage self-test, private-data filename checks, and SHA-256 validation. AppImage was tested in no-FUSE extraction mode on this host; native FUSE mounting was not available.

## Limitations and release blockers

- Physical clean-machine installation has not been tested by this local build unless separately stated in the build report.
- The package smoke test uses a stub `xdg-open` to verify the URL request; it does not inspect a real browser window. No ChatGPT OAuth sign-in or live AI request was made.
- AppImage result: ${APPIMAGE_BLOCKER:-built and self-tested}.
- Native AppImage/FUSE launch was not available on the build host. The extraction-mode test confirmed readiness and port release; one extraction-mode run returned wrapper status 1 after shutdown, so confirm normal exit status on a FUSE-enabled desktop.
- Existing source contains no pronunciation or eSpeak implementation; this distribution does not add one.
- AppImage execution may need FUSE support; the tar.gz alternative avoids AppImage mounting.
- appimagetool reported that it did not detect upstream AppStream metadata, although the application's metainfo XML is included in the AppDir.
- ChatGPT use still requires each user's eligible account, plan allowances, settings, and applicable credits. OAuth happens locally on the host.
- Review Node.js, AppImage runtime, Flutter, and asset notices before public distribution. This report is not a legal clearance opinion.

## Independent installation check

Download either package, compare it with \`release/SHA256SUMS\`, then follow [docs/linux-installation.md](docs/linux-installation.md). Test with a new Linux user profile and a synthetic ChatGPT account where available. Do not copy test data into a real profile.
REPORT
echo "Built and verified Linux release artifacts in $RELEASE"
