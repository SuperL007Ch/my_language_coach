# Install Language Coach on an Apple Silicon Mac

This guide is for the planned macOS beta on an M1 or newer Apple Silicon Mac. A signed and notarised download is not available yet. Do not bypass Gatekeeper for an unsigned build. The maintainer must complete the macOS release steps in [macOS packaging](macos-packaging.md) before sharing an installable beta.

## Install from a signed beta DMG

When a signed, notarised beta is provided:

1. Download `LanguageCoach-<version>-macos-arm64.dmg` from the project’s official release page. Check its SHA-256 value against the published checksum.
2. Double-click the DMG. Drag **Language Coach** onto the **Applications** shortcut in the window.
3. Eject the mounted Language Coach disk image in Finder.
4. Open **Applications → Language Coach**. macOS may ask you to confirm opening an identified developer’s app. Check the displayed publisher and proceed only when it matches the release information.
5. Language Coach opens the local application in your default browser. Sign in with your own eligible ChatGPT account on this Mac.
6. Use **Write** for a correction or **Practice** to start a learning session.
7. To stop the local service, use **Settings → About → Quit Language Coach** and confirm. Closing the browser tab leaves the local service running.

AI access is subject to your own ChatGPT plan, allowances, settings and applicable credits. Language Coach does not include an API key or a separately billed fallback.

## Upgrade

Quit Language Coach, move the older app to Trash if desired, install the newer DMG in Applications, and launch the new copy. Learning data remains in `~/Library/Application Support/Language Coach/`, outside the application bundle. Do not remove that folder when upgrading.

## Export, restore and remove personal data

Use the learning-data export in Settings before moving or replacing a computer. Keep exported files in a private location. The application stores its SQLite history and backups in `~/Library/Application Support/Language Coach/`. To restore a backup, follow the application’s export/import controls and troubleshooting guide; do not overwrite database files while the app is running.

Uninstalling the app does not remove personal data. For complete removal, first quit the application, export anything you want to keep, then remove `~/Library/Application Support/Language Coach/` in Finder. This is permanent. Also remove any exported backups you no longer want.

## Private iPhone access (optional)

Desktop operation does not require Tailscale. For private access from a trusted iPhone, install Tailscale independently on both devices, configure private Tailscale Serve access on the Mac, and pair the phone in **Settings → Connected devices**. Follow [Private device access](private-device-access.md). Do not enable Funnel or router port forwarding. The Mac must remain awake and Language Coach must be running; its history is not automatically copied to a separate phone installation.

## Current status

The macOS package source targets Apple Silicon, but it has not yet been built or tested on macOS. A genuine DMG, Gatekeeper validation, browser launch, Keychain behaviour, Tailscale pairing and M1 testing remain release checks.
