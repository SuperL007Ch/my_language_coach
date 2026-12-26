#!/usr/bin/env bash
set -euo pipefail

if [[ $# -ne 1 ]]; then
  echo "Usage: $0 APPDIR-or-archive.tar.gz" >&2
  exit 2
fi
input=$1
check_entry(){
  local entry=${1#./} name
  name=${entry##*/}
  name=$(printf '%s' "$name" | tr '[:upper:]' '[:lower:]')
  case "$name" in
    siwc-credentials.json|credentials.json|*credentials*.json|*.sqlite|*.sqlite-*|*.sqlite3|*.db|*.db-*|backup.json*|*.pem|*.key|.env|.env.*|*.learning.json|learning-history*.json|history-export*.json|device-sessions*)
      echo 'Package check rejected a credential, database, or personal history filename.' >&2
      return 1
      ;;
  esac
}

if [[ -d "$input" ]]; then
  while IFS= read -r -d '' entry; do check_entry "${entry#"$input"/}"; done < <(find "$input" -type f -print0)
elif [[ -f "$input" ]]; then
  while IFS= read -r entry; do check_entry "$entry"; done < <(tar -tzf "$input")
else
  echo 'Package check input is missing.' >&2
  exit 1
fi
echo 'Package content filename check passed.'
