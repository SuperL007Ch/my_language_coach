#!/usr/bin/env bash
set -euo pipefail
if [[ $# -ne 3 ]]; then
  echo "Usage: $0 APPDIR OUTPUT.tar.gz SOURCE_DATE_EPOCH" >&2
  exit 2
fi
appdir=$(cd -- "$1" && pwd)
output=$2
epoch=$3
portable_dir="${output}.contents"
rm -rf -- "$portable_dir"
mkdir -p -- "$portable_dir"
cp -a -- "$appdir"/. "$portable_dir"/
cat > "$portable_dir/LanguageCoach" <<'LAUNCHER'
#!/bin/sh
set -eu
exec "$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)/AppRun" "$@"
LAUNCHER
chmod 0755 "$portable_dir/LanguageCoach" "$portable_dir/AppRun"
mkdir -p -- "$(dirname -- "$output")"
tar --sort=name --mtime="@$epoch" --owner=0 --group=0 --numeric-owner \
  --mode='u+rwX,go+rX,go-w' -czf "$output" -C "$portable_dir" .
rm -rf -- "$portable_dir"
[[ -s "$output" ]] || { echo 'Portable archive was not created.' >&2; exit 1; }
