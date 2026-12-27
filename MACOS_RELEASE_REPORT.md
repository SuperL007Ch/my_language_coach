# macOS distribution implementation report

## Implemented source

- Added an Apple Silicon macOS app-bundle template, LaunchServices metadata, hidden app launcher, icon source, Node runtime pin, launcher implementation and launcher tests.
- Added `scripts/build-release-macos.sh` for Flutter/backend checks, official Node.js runtime verification, app assembly, optional Developer ID signing/notarisation, DMG creation, SHA-256, and a build report.
- Added end-user macOS installation and maintainer packaging guides.
- App data is configured for `~/Library/Application Support/Language Coach`; caches and diagnostics use the corresponding macOS Library folders. Backend ports stay on `127.0.0.1`. Tailscale remains optional.

## Verification environment

This task is running on Linux x86_64. The macOS builder intentionally stops on Linux before creating a misleading `.app` or DMG. The Apple Silicon runtime is pinned to official Node.js 22.24.0 ARM64, SHA-256 `3c50870c74752340f1413be9b5005f1b1d71dbbe8e1a890a9425568614a75b5b`. On a real macOS builder, the script checks `node:sqlite` from that bundled runtime.

No macOS app or DMG artifact has been generated or tested here. Gatekeeper, signing, notarisation, Keychain, Finder drag-and-drop and M1 runtime behaviour remain unverified. No live ChatGPT requests are part of packaging tests.

## Security and privacy notes

- The package assembly refuses known SQLite, credential and backup filenames in the app bundle.
- Node runtime, project licence and third-party notices are intended to ship with the bundle.
- Current OAuth credential storage remains a mode-`0600` file, not Keychain. This is a release review item.
- The launcher checks health endpoints and will not kill an unidentified process occupying a port.
- The bundle uses a pinned official Node.js archive and checksum. The checksum should also be checked against Node.js’s signed release checksum by maintainers.

## Release blockers and next steps

1. Run all validation commands on the project’s supported Flutter/Node environment.
2. Build on an Apple Silicon Mac and verify `node:sqlite`, app icon assembly, DMG mount and drag-to-Applications behaviour.
3. Obtain and use Developer ID signing and Apple notarisation before public distribution. Never tell users to disable Gatekeeper.
4. Complete clean-user tests for first launch, duplicate launch, port collision, quit, OAuth, synthetic SQLite persistence, upgrade and optional Tailscale pairing.
5. Decide whether OAuth secrets should be migrated to Keychain and implement/test it before claiming Keychain support.
6. Review current third-party notices and Node redistribution terms for the actual bundle.

The release command, once run on macOS, is `bash scripts/build-release-macos.sh`. Exact beta installation and test steps are in [macOS installation](docs/macos-installation.md).
