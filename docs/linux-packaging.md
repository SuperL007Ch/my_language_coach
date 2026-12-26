# Linux release packaging (developers)

## Target and prerequisites

The release command targets Linux x86_64 and bundles Node.js 22.22.1, which supplies the existing `node:sqlite` implementation. The build and simulated launch tests ran on Ubuntu 26.04.1 LTS x86_64 (glibc 2.43). The package expects glibc 2.28 or later and standard desktop components such as a browser opener. Actual compatibility on older distribution releases remains to be confirmed in a clean-machine test.

The build host needs Linux x86_64, Flutter, Node.js 22.22.1, npm, `tar`, `sha256sum`, and `mksquashfs`. The script downloads the pinned Node runtime, AppImage tool, and AppImage runtime with HTTPS and checks hard-coded SHA-256 values before use. It does not use Python or install system packages. Downloads and work files remain in ignored project-local directories.

## Build

From the repository root:

```sh
bash scripts/build-release-linux.sh
```

The command resolves Flutter dependencies under the lockfile, runs analysis and tests, builds Flutter Web, installs exact npm lockfile dependencies, runs backend tests and compilation, assembles AppDir, builds AppImage and portable archive, verifies both, and writes checksums and reports.

To run package checks separately after a build:

```sh
packaging/linux/verify-package.sh \
  release/LanguageCoach-0.1.0-beta.1-x86_64.AppImage \
  release/LanguageCoach-0.1.0-beta.1-linux-x86_64.tar.gz \
  release/SHA256SUMS
```

## Build inputs and pinning

Pinned tool inputs:

- Node.js `22.22.1`, official Node release archive, SHA-256 `9a6bc82f9b491279147219f6a18add1e18424dce90d41d2a5fcd69d4924ba3aa`.
- AppImage `appimagetool` `1.9.1`, official x86_64 release, SHA-256 `ed4ce84f0d9caff66f50bcca6ff6f35aae54ce8135408b3fa33abfc3cb384eb0`.
- AppImage type-2 runtime `20251108`, official x86_64 release, SHA-256 `2fca8b443c92510f1483a883f60061ad09b46b978b2631c807cd873a47ec260d`.

The AppImage tool receives the explicitly pinned type-2 runtime, so it does not choose a moving runtime during packaging. The portable archive does not depend on AppImage or FUSE.

## Reproducibility and user state

Tar ordering, timestamps, owner, group, and permissions are normalized using `SOURCE_DATE_EPOCH` (default: source commit timestamp). Flutter's output and AppImage tooling may still vary across SDK or host versions. AppDir, tool downloads, and release files are ignored by Git. The build never reads the developer's credentials or real learning database. The packaged launcher leaves `COACH_DATA_DIR` behavior unchanged and does not place writable content in the AppDir.

## Test scope and limitations

The package smoke test uses a temporary configuration directory with synthetic SQLite records. It launches under a minimal PATH without Node, npm, Flutter, Python, or Tailscale, checks duplicate launch and unrelated port occupation, relocates the extracted package, makes the install tree read-only, restarts it, verifies that test records remain, and requests clean shutdown. This is dependency-isolation testing on the build host, not a clean Ubuntu VM test. Physical distribution testing remains required.

The source checkout has no pronunciation or eSpeak implementation. This package does not add speech output. The browser may have its own voice support only if later application code implements it.
