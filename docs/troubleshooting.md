# Troubleshooting

## Local page does not load

- Confirm the backend and frontend start-up processes are running and bound to loopback.
- Check that Flutter web output and the TypeScript backend were built from the current checkout. Run `bash start-private.sh` to rebuild both for the private setup.
- Do not browse to a phone-local `127.0.0.1`; that address refers to the phone itself.

## ChatGPT sign-in or AI request fails

- Complete sign-in on the host PC. OAuth credentials and the callback are host-local; a paired device cannot perform host sign-in.
- Check the host's network access and the eligibility, allowance, model availability, settings, and credits of the connected ChatGPT account.
- If sign-in state is stale, use the app's sign-out and sign in again on the host. Do not share credential files or tokens in a bug report.

## Private device cannot connect

- Verify Tailscale is connected on both host and phone and that the phone uses the HTTPS address shown in Settings → Connected devices.
- Confirm Tailscale Serve points only at the intended loopback private listener. Do not enable Funnel, port forwarding, or a generic public reverse proxy.
- Create a new code on the host if the previous one expired or was used. Revoke a device that is lost or no longer trusted.

## Learning history looks missing

- Sign in with the same ChatGPT account; records are isolated by account.
- Use Settings → Reload shared history on a paired device. For old browser-only data, open the app in the original browser profile and use Recover browser history on the host.
- Export history before recovery or deletion. Do not remove SQLite files or backups as an initial troubleshooting step. Keep a copy and consult [Security](../SECURITY.md) before sharing diagnostics.

## Build or test failure

Check installed Flutter/Dart and Node versions, then run `flutter pub get` and `npm ci` in `functions`. See the exact compiler/test output; do not suppress a failure by deleting lockfiles or stored user data.

## AppImage does not open

Check that the file is allowed to execute in its file Properties. If the desktop reports missing FUSE or mounting failure, use the portable `.tar.gz` alternative and start `LanguageCoach` from the extracted folder. The portable package still requires a normal Linux desktop browser and `xdg-open` to open the interface.

## Local port is occupied

Language Coach uses `127.0.0.1:1455` and `127.0.0.1:5173`. It will not stop an unrelated process or open an unidentified service. Close the other app or wait until the port is free, then launch Language Coach again. If another Language Coach instance is healthy, launching a second copy opens the existing page instead.

## Bundled runtime or configuration problem

Re-download or re-extract the full package if it reports missing runtime files. If the user configuration directory is not writable or the disk is full, correct that issue before retrying. Do not remove the configuration directory to troubleshoot; it contains local credentials, SQLite records, and backups. Consult [Privacy](../PRIVACY.md) before sharing any diagnostic information.
