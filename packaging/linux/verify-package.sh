#!/usr/bin/env bash
set -euo pipefail
root=$(cd -- "$(dirname -- "$0")/../.." && pwd)
if [[ $# -ne 3 ]]; then
  echo "Usage: $0 APPIMAGE PORTABLE.tar.gz SHA256SUMS" >&2
  exit 2
fi
appimage=$1
portable=$2
checksums=$3
bash "$root/packaging/linux/check-package-content.sh" "$portable"
for file in "$portable" "$checksums"; do
  [[ -s "$file" ]] || { echo "Missing release artifact: $file" >&2; exit 1; }
done
(cd -- "$(dirname -- "$checksums")" && sha256sum --check --strict "$(basename -- "$checksums")")
if [[ "$appimage" != - ]]; then
  [[ -s "$appimage" ]] || { echo "Missing AppImage artifact: $appimage" >&2; exit 1; }
  node "$root/packaging/linux/tests/package-smoke.mjs" "$portable" "$appimage"
  APPIMAGE_EXTRACT_AND_RUN=1 "$appimage" --self-test
else
  node "$root/packaging/linux/tests/package-smoke.mjs" "$portable"
  echo 'AppImage unavailable; portable integration tests passed.'
fi
echo 'Release artifact verification passed.'
