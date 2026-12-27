# Build and sign the macOS package

The macOS release builder must run on an Apple Silicon Mac. It cannot produce a genuine `.app`, DMG or valid macOS code signature on Linux. It builds `Language Coach.app` and `LanguageCoach-<version>-macos-arm64.dmg`.

## Developer prerequisites

- Apple Silicon Mac running macOS 12 or later (minimum target is provisional until tested).
- Flutter SDK, Node.js 22.24.0, npm, Git, and Apple command-line tools including `hdiutil`, `ditto`, `sips`, `iconutil`, and `codesign`.
- Network access to the official Node.js download host and the project’s dependency registries.
- A local checkout with the Flutter and npm lockfiles.

From the repository root run:

```sh
bash scripts/build-release-macos.sh
```

The builder runs Flutter analysis/tests/web build, backend tests/build, launcher tests, downloads the pinned official ARM64 Node.js archive with a fixed SHA-256 check, assembles the app bundle, and creates the DMG and checksum under `release/`. No system-wide packages are installed. The app includes the Node executable and only compiled backend code; npm and development dependencies are not needed by users.

## Signing and notarisation

An unsigned local build is suitable only for development by its builder. Do not ask beta users to disable Gatekeeper or use an unsafe bypass. For distribution, the maintainer needs an Apple Developer Program account and a valid **Developer ID Application** certificate. Configure the signing identity and a `notarytool` Keychain profile, then run:

```sh
MACOS_SIGN_IDENTITY='Developer ID Application: <publisher> (<team-id>)' \
MACOS_NOTARY_PROFILE='<notarytool-keychain-profile>' \
bash scripts/build-release-macos.sh
```

The script signs with hardened runtime, verifies the app signature, submits the app to Apple’s notarisation service, staples the ticket, creates the DMG, signs the DMG and writes SHA-256 output. Certificate setup, Keychain profile creation, Apple review, Gatekeeper checks and clean-machine tests must be completed on macOS. Keep signing credentials outside this repository.

## Data and private mobile access

The packaged process sets `COACH_DATA_DIR` to `~/Library/Application Support/Language Coach`; upgrades must leave that folder untouched. OAuth callback and application listeners remain loopback-only by default. Private Tailscale access remains opt-in and must be configured separately. No app-bundle credential, account session, database, or learning backup is allowed.

The current backend stores OAuth credentials in a private-permission file in the application support directory; macOS Keychain migration is not implemented. Before a public beta, review this storage choice and test the complete OAuth flow on a clean macOS account. Do not claim Keychain protection.

## Release checks still required

Test the signed and notarised DMG on a clean M1 Mac with no developer tools installed: install by drag-and-drop, launch without Terminal, authorize a fresh ChatGPT account, restart and upgrade while preserving a synthetic learning database, verify duplicate launch and port conflicts, use the Quit action, and test optional Tailscale pairing. Capture exact macOS and hardware versions in the release report. Linux launcher tests are not a substitute for these checks.
