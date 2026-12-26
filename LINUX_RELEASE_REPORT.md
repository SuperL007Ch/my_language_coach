# Language Coach Linux release report

See [the generated build report](release/BUILD_REPORT.md) and [Linux installation guide](docs/linux-installation.md).

## Artifacts

- `release/LanguageCoach-0.1.0-beta.1-x86_64.AppImage` — 54213112 bytes, SHA-256 `0298ac3407e4717db715b43f9e896a4766fe2a31058ad0d89648d98c11fd2069`.
- `release/LanguageCoach-0.1.0-beta.1-linux-x86_64.tar.gz` — 58102069 bytes, SHA-256 `e75ccb501bfa26122495d73309f3009247541a23824d0484329d0a935b394c6e`.
- `release/SHA256SUMS` — checksum manifest.

## Runtime and architecture

The package targets Linux x86_64 and bundles Node.js 22.22.1 with built-in SQLite. The build and simulated package tests ran on Ubuntu 26.04.1 LTS x86_64 with glibc 2.43. It expects glibc 2.28 or later plus standard desktop components such as a browser opener. It does not require Flutter, Dart, Node.js, npm, Git, Python, or Tailscale on the user's PATH. Learning data remains in the existing user configuration directory.

## Verification

The build runs Flutter analysis/tests/web build, backend tests/build, launcher tests, clean-profile startup, isolated portable and AppImage launch tests with a restricted PATH, duplicate-launch and unrelated-port safety checks, synthetic SQLite restart/move persistence, abrupt-launcher recovery and stale-lock restart, AppImage self-test, private-data filename checks, and SHA-256 validation. AppImage was tested in no-FUSE extraction mode on this host; native FUSE mounting was not available.

## Limitations and release blockers

- Physical clean-machine installation has not been tested by this local build unless separately stated in the build report.
- The package smoke test uses a stub `xdg-open` to verify the URL request; it does not inspect a real browser window. No ChatGPT OAuth sign-in or live AI request was made.
- Native AppImage/FUSE launch was not available on the build host. The extraction-mode test confirmed readiness and port release; one extraction-mode run returned wrapper status 1 after shutdown, so confirm normal exit status on a FUSE-enabled desktop.
- AppImage result: built and self-tested.
- Existing source contains no pronunciation or eSpeak implementation; this distribution does not add one.
- AppImage execution may need FUSE support; the tar.gz alternative avoids AppImage mounting.
- appimagetool reported that it did not detect upstream AppStream metadata, although the application's metainfo XML is included in the AppDir.
- ChatGPT use still requires each user's eligible account, plan allowances, settings, and applicable credits. OAuth happens locally on the host.
- Review Node.js, AppImage runtime, Flutter, and asset notices before public distribution. This report is not a legal clearance opinion.

## Independent installation check

Download either package, compare it with `release/SHA256SUMS`, then follow [docs/linux-installation.md](docs/linux-installation.md). Test with a new Linux user profile and a synthetic ChatGPT account where available. Do not copy test data into a real profile.
