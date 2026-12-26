#!/usr/bin/env bash
set -euo pipefail
if [[ $# -ne 4 ]]; then
  echo "Usage: $0 APPDIR OUTPUT.APPIMAGE APPIMAGETOOL RUNTIME" >&2
  exit 2
fi
appdir=$(cd -- "$1" && pwd)
output=$2
tool=$3
runtime=$4
[[ -x "$tool" ]] || { echo "Verified appimagetool is missing: $tool" >&2; exit 1; }
[[ -r "$runtime" ]] || { echo "Verified AppImage runtime is missing: $runtime" >&2; exit 1; }
mkdir -p -- "$(dirname -- "$output")"
ARCH=x86_64 APPIMAGE_EXTRACT_AND_RUN=1 "$tool" --runtime-file "$runtime" "$appdir" "$output"
[[ -s "$output" ]] || { echo 'appimagetool did not create an output file.' >&2; exit 1; }
chmod 0755 "$output"
