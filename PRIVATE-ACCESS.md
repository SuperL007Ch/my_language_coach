# Personal access from an iPhone or another computer

This is a private, single-owner setup. Use your own trusted devices and personal account. The PC must stay awake and online. The browser on a paired device can read learning data, submit corrections and exercise answers, save progress and use your existing ChatGPT allowance. Keep your pairing codes private.

## Setup

1. Install Tailscale on your Linux PC and iPhone. Sign in with the same personal Tailscale identity on both. Use an untagged personal machine with a DNS name in your tailnet. Enable MagicDNS and HTTPS certificates if Tailscale prompts you. Tailscale HTTPS certificates publish the machine's DNS name in public certificate transparency logs.
2. On the PC, export your learning history from Settings as a precaution. Stop existing Flutter and backend processes. From the project folder run `bash start-private.sh`. This compiles both components using your installed dependencies. For a fresh checkout, run `flutter pub get` and `(cd functions && npm ci)` first.
3. On the PC open http://127.0.0.1:5173 and sign in to ChatGPT as usual. Keep OAuth on the PC.
4. In a separate terminal run `tailscale serve status`. If HTTPS port 443 is already used by another app, stop and review the existing configuration first. Otherwise run `tailscale serve --bg --https=443 http://127.0.0.1:5174`. Follow any Tailscale instructions. Verify the resulting private URL matches the one printed by the startup script.
5. On the PC choose Settings → Connected devices → Create code. Open the private HTTPS address on your phone in Safari with Tailscale active. Enter a device name and the eight digits. The code works once within two minutes, with a maximum of five attempts. A new code invalidates the previous one.
6. On the PC press Refresh in Connected devices. Revoke a device there to block subsequent requests. Previously displayed data may remain on the device. Sign out on the phone to disconnect just that session. Sessions expire after 12 hours or when the server restarts. A Home Screen app may need its own pairing.

## Routine use

After the first build, run `bash start-private.sh --skip-build` on the PC. Rebuild after source updates. Serve runs separately. To disable the private HTTPS route, run `tailscale serve --https=443 off` then check `tailscale serve status`. Stop the local app with Ctrl+C.

Refresh the page before switching devices to see recent statistics. Save changes on only one device at a time. Conflicting writes are rejected. Reload after a conflict. Settings for backups, deletion, device management and AI model selection are PC-only. Use the private web app only on a trusted PC. A process running locally on the host has privileged access.

## Troubleshooting

- Use the exact HTTPS URL, without a port suffix. An IP address or localhost on the phone will not work.
- Access denied usually means the signed-in Tailscale identity differs from the PC owner, an origin is wrong, or Serve identity headers are missing. Tagged clients are unsupported. Never use Funnel, public port forwarding or a generic proxy. Only port 5174 is for Serve. Never forward port 5173 or 1455.
- This setup presumes a personally controlled host and tailnet. Only use your own session, subject to your provider's plan rules. It is not a public multi-user service.
- To return to desktop development, stop the private server and use your existing localhost configuration.

See https://tailscale.com/docs/features/tailscale-serve and https://tailscale.com/docs/reference/tailscale-cli/serve .
