# Private device access with Tailscale Serve

This optional setup lets a personally owned phone or other device use the Language Coach host over a private tailnet. The host PC remains responsible for ChatGPT sign-in, AI requests, and SQLite learning history. Do not use this as a public service.

## Requirements and cautions

- A Linux host running the app and Tailscale, and a trusted client device running Tailscale.
- Sign in both devices to a tailnet you control. This guide uses placeholders: `<TAILNET_HTTPS_ORIGIN>` means the HTTPS DNS name shown by your Tailscale configuration; `<PROJECT_DIR>` means the checkout path on the host.
- Tailscale Serve must provide HTTPS on the private tailnet. Certificate issuance can publish the machine DNS name in public certificate-transparency logs.
- Do not enable Tailscale Funnel, router port forwarding, or public reverse-proxy access. Do not expose ports 5173, 5174, or 1455 publicly.

## Start the host

1. Export learning history in Settings as a precaution.
2. From `<PROJECT_DIR>`, run `bash start-private.sh`. For a clean checkout, install Flutter and npm dependencies first as described in [installation](installation.md).
3. On the host, open the local app and complete ChatGPT sign-in there. Keep the host running.
4. Inspect the existing Tailscale Serve configuration before changing it. Configure only the private HTTPS origin to proxy to the loopback private listener at `http://127.0.0.1:5174`. Follow Tailscale's current instructions for `tailscale serve`; do not use Funnel.
5. On the host open Settings → Connected devices → Create code.
6. On the phone, activate Tailscale and open `<TAILNET_HTTPS_ORIGIN>`. Enter a device name and the one-time pairing code.
7. Refresh the Connected devices list on the host to see the paired session. Revoke it there when no longer needed.

Codes are single-use and expire after two minutes. Sessions are limited in duration and are cleared when the backend restarts. A paired browser can use shared learning history and request AI actions through the host account, but it does not receive OAuth credentials. Previously displayed or exported data can remain on a device after revocation.

## Stop private access

Stop the host process with Ctrl+C. Then turn off the Tailscale Serve mapping using the current Tailscale CLI syntax for your installed version and verify with `tailscale serve status`. Avoid replacing an existing Serve configuration without reviewing it first.

For pairing or connection problems, see [troubleshooting](troubleshooting.md). For exact current Serve options, consult the [Tailscale Serve documentation](https://tailscale.com/docs/features/tailscale-serve).
