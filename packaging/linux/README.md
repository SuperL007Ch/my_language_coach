# Linux package tooling

This directory contains the AppImage entry point, desktop metadata, original SVG icon, local launcher, package builders, verifier, and synthetic launcher tests.

From the project root, run:

```sh
bash scripts/build-release-linux.sh
```

The build pins Node.js 22.22.1, appimagetool 1.9.1, and AppImage type-2 runtime 20251108 by SHA-256. It does not install system packages. Temporary downloads and generated release binaries are ignored by Git. The portable archive is built and tested independently of AppImage tooling.

For user-facing installation instructions, see [docs/linux-installation.md](../../docs/linux-installation.md). For prerequisites and release details, see [docs/linux-packaging.md](../../docs/linux-packaging.md).

No pronunciation implementation exists in the source checkout. The package does not add eSpeak or a paid speech service.
