# Security policy

## Supported versions

There is no published stable release yet. Until the first release, security fixes are made against the current development branch. Planned release `v0.1.0 Beta` will be supported only as stated in its release notes; no support window is promised yet.

## Reporting a vulnerability

Please do not publish exploitable details in a public issue. Check the repository's GitHub **Security** tab for private vulnerability reporting. If private reporting is not enabled, a private reporting channel must be configured before public release; do not include sensitive exploit details in public issues while no private channel is available.

For non-sensitive questions, use the public issue tracker. Include affected version/commit, operating system, reproduction steps with fictional data, and impact. Do not attach credentials, tokens, databases, private correspondence, or unredacted logs.

## Deployment guidance

- Keep the backend bound to loopback and do not forward its ports from a router or expose them to the public internet.
- ChatGPT OAuth is intended to run on the host PC. Never copy host credentials to a phone or another client.
- Pair only devices you control. Pairing codes are short-lived and single-use; revoke lost or retired devices promptly. Tailscale Serve is for private tailnet access; do not enable Funnel.
- Protect `~/.config/my-language-coach`, SQLite files, JSON backups, and exported history with operating-system access controls and encrypted host backups.
- Keep Node.js, Flutter, the operating system, and Tailscale up to date. Run the application as an unprivileged user and restrict tailnet membership.
- Local storage permissions do not replace full-disk encryption. Protect browser profiles and exported files as well.

Security claims and deployment boundaries are documented in [Privacy](PRIVACY.md), [installation](docs/installation.md), and [private-device access](docs/private-device-access.md).
