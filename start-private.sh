#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
if [[ -z "${COACH_REMOTE_ORIGIN:-}" || -z "${COACH_REMOTE_LOGIN:-}" ]]; then
  command -v tailscale >/dev/null || { echo 'Install Tailscale and sign in first.' >&2; exit 1; }
  info="$(tailscale status --json | node --input-type=module -e '
    import {readFileSync} from "node:fs";
    const status=JSON.parse(readFileSync(0,"utf8"));
    const user=status.User?.[status.Self?.UserID]?.LoginName;
    if(status.BackendState!=="Running" || !user || !status.Self?.DNSName) throw Error("Sign in to Tailscale on your PC with your personal account.");
    console.log("https://"+status.Self.DNSName.replace(/\.$/,""));
    console.log(user);
  ')"
  export COACH_REMOTE_ORIGIN="${info%%$'\n'*}"
  export COACH_REMOTE_LOGIN="${info#*$'\n'}"
fi
export COACH_BACKEND_PORT=1455
export COACH_ALLOWED_ORIGINS=http://127.0.0.1:5173
if [[ "${1:-}" != --skip-build ]]; then
  (cd functions && npm run build)
  flutter build web --no-web-resources-cdn
fi
test -s build/web/coach.js && test -s functions/dist/devices.js || { echo 'Build missing. Run without --skip-build.' >&2; exit 1; }
exec node functions/dist/server.js --private
