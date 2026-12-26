# Bundled runtime notices

This file is included in the Linux packages. It supplements the root `THIRD_PARTY_NOTICES.md`; it does not replace upstream notices or establish complete legal clearance.

## Node.js

The package bundles the official Node.js v22.22.1 Linux x64 binary. Its complete upstream `LICENSE` file is copied to `usr/share/licenses/language-coach/node/LICENSE` in the package. Node.js includes third-party components; the copied Node licence provides the upstream notice list and terms.

Source and release: <https://nodejs.org/dist/v22.22.1/>.

## AppImage type-2 runtime

The AppImage embeds the unmodified x86_64 type-2 runtime from AppImage/type2-runtime release `20251108`, SHA-256 `2fca8b443c92510f1483a883f60061ad09b46b978b2631c807cd873a47ec260d`. The runtime is built from open-source components and includes statically linked code. Upstream project and release: <https://github.com/AppImage/type2-runtime/releases/tag/20251108>.

The runtime distribution references its own license and notices; a release review must verify the exact license texts and attribution obligations for the runtime and its linked dependencies before publication. This beta packaging note does not claim that review is complete.

## Application and frontend

Language Coach original project code is AGPL-3.0-only. The package also includes the root `LICENSE`, `NOTICE`, `THIRD_PARTY_NOTICES.md`, Flutter-generated web assets, and the project's generated app icon. Third-party Flutter/Dart notices are documented separately and must be reviewed for the exact locked and bundled versions.
